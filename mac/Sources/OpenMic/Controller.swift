import AppKit
import ApplicationServices

/// What the extension found in the ChatGPT tab.
struct Health: Equatable {
    var tab: Bool
    var ready: Bool
    var loggedIn: Bool
    var mic: Bool

    enum Fix: String { case openTab = "Open ChatGPT", reloadTab = "Reload tab", showTab = "Show tab" }

    /// The first problem, with the fix to offer. nil when all is well.
    var problem: (message: String, fix: Fix)? {
        if !tab { return ("No ChatGPT tab is open.", .openTab) }
        if !ready { return ("The ChatGPT tab is asleep or still loading.", .reloadTab) }
        if !loggedIn { return ("You are logged out of ChatGPT. Log in, then check again.", .showTab) }
        if !mic { return ("ChatGPT's dictation button was not found.", .reloadTab) }
        return nil
    }
}

/// Dictation state machine: hotkey in, extension commands out, paste and history at the end.
@MainActor
final class Controller: ObservableObject {
    enum State: Equatable {
        case idle, starting, recording(since: Date), transcribing
        case failed(String)
    }

    /// A press held longer than this is push-to-talk: releasing it stops.
    static let holdThreshold: TimeInterval = 0.4

    @Published var state: State = .idle { didSet { syncPill(); syncEnterKey(); stateChangedAt = Date() } }
    private var stateChangedAt = Date()
    @Published var connected = false { didSet { if connected { checkHealth() } else { health = nil } } }
    /// Last health report from the extension. nil until the first reply.
    @Published private(set) var health: Health?
    @Published var axTrusted = AXIsProcessTrusted()
    @Published private(set) var pillPhase: PillPhase?
    /// The extension is loading a fresh ChatGPT tab before it can record.
    @Published private(set) var openingTab = false { didSet { syncPill() } }

    let meter = AudioMeter()
    let store: Store
    private let bridge = Bridge()
    private let hotkey = Hotkey()
    private let enterKey = EnterKey()
    private var overlay: OverlayWindow?
    private var notches: [NotchWindow] = []
    /// The notch island shows status instead of the bottom pill.
    @Published private(set) var islandActive = false
    /// The app the transcript will be pasted into.
    @Published private(set) var targetApp: NSRunningApplication?
    private var startedAt: Date?
    private var startedByThisPress = false
    private var pendingStop = false
    private var autoStop: Timer?
    private var flash: PillPhase? { didSet { syncPill() } }
    private var flashToken = UUID()
    /// Current session. Events carrying another sid are stale (for example after Esc) and ignored.
    private var sid = ""

    init(store: Store) {
        self.store = store
        DispatchQueue.main.async { [weak self] in self?.boot() }
    }

    private func boot() {
        if Snapshots.dir != nil { Snapshots.run(store: store, ctl: self); return }
        Prefs.applyAppearance()
        store.purge(olderThanDays: Prefs.retentionDays)
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.store.purge(olderThanDays: Prefs.retentionDays) }
        }
        overlay = OverlayWindow(controller: self)
        syncNotches()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.notches = []; self?.syncNotches() }
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.syncNotches(); self?.syncEnterKey() }
        }

        bridge.onConnectionChange = { [weak self] up in self?.connected = up }
        bridge.onMessage = { [weak self] m in self?.handle(m) }
        bridge.start()

        hotkey.onDown = { [weak self] in self?.keyDown() }
        hotkey.onUp = { [weak self] held in self?.keyUp(held) }
        hotkey.onChord = { [weak self] in self?.chord() }
        hotkey.onEscape = { [weak self] in self?.cancel() }
        hotkey.onRepaste = { [weak self] in self?.repasteLast() }
        enterKey.onEnter = { [weak self] in self?.stop() }
        Paster.trackFrontmostApp()
        hotkey.start()
        // Read-only check of the ChatGPT tab, so a recording this app lost track of is found again.
        // Runs only during a dictation and for a minute after; otherwise nothing is polled.
        Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if case .idle = self.state, Date().timeIntervalSince(self.stateChangedAt) > 60 { return }
                self.checkHealth()
            }
        }

        // On first run the setup window asks for Accessibility as step 1.
        if !axTrusted && OnboardingWindow.done { requestAccessibility() }
        // Pick up the permission once granted, without a relaunch.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let now = AXIsProcessTrusted()
                if now && !self.axTrusted { self.hotkey.restart() }
                self.axTrusted = now
            }
        }
    }

    func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: Enter key

    /// The Enter tap runs only while recording with the setting on.
    private func syncEnterKey() {
        let recording: Bool
        switch state {
        case .starting, .recording: recording = true
        default: recording = false
        }
        enterKey.setActive(recording && Prefs.enterStops && AXIsProcessTrusted())
    }

    // MARK: pill

    private func syncPill() {
        guard Prefs.showPill else { pillPhase = nil; return }
        switch state {
        // "Starting mic" is hidden by default so the pill appears only once recording starts.
        // "Opening ChatGPT" always shows: it takes seconds and the user needs to know why.
        case .starting: pillPhase = openingTab || Prefs.showStartingPill ? .standby(openingTab: openingTab) : nil
        case .recording(let since): pillPhase = .listening(since: since)
        case .transcribing: pillPhase = .transcribing
        case .idle, .failed: pillPhase = flash
        }
    }

    private func showFlash(_ p: PillPhase, for seconds: Double) {
        let token = UUID()
        flashToken = token
        flash = p
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.flashToken == token else { return }
            self.flash = nil
        }
    }

    // MARK: hotkey

    private func keyDown() {
        switch state {
        case .idle, .failed:
            startedByThisPress = true
            start()
        case .starting, .recording:
            startedByThisPress = false
            stop()
        case .transcribing:
            break
        }
    }

    private func keyUp(_ held: TimeInterval) {
        guard startedByThisPress, held >= Controller.holdThreshold else { return }
        stop()
    }

    /// Right Option was used to type a character, not to dictate.
    private func chord() {
        guard startedByThisPress else { return }
        startedByThisPress = false
        cancel()
    }

    // MARK: actions

    func toggle() {
        switch state {
        case .idle, .failed: startedByThisPress = false; start()
        case .starting, .recording: stop()
        case .transcribing: cancel(force: true)
        }
    }

    /// Fixes a mismatch between this app and the ChatGPT tab, for example after a password prompt
    /// interrupted a recording. Waits 8 seconds after any state change so normal transitions settle.
    private func reconcile(tabRecording: Bool?, ready: Bool) {
        guard ready, let tabRecording, Date().timeIntervalSince(stateChangedAt) > 8 else { return }
        switch state {
        case .idle, .failed where tabRecording:
            // ChatGPT is still recording. Take it over so the next key press stops it and pastes.
            guard tabRecording else { return }
            sid = UUID().uuidString
            targetApp = Paster.lastExternalApp
            pendingStop = false
            flash = nil
            startedAt = Date()
            meter.start()
            state = .recording(since: startedAt!)
            autoStop?.invalidate()
            autoStop = Timer.scheduledTimer(withTimeInterval: Prefs.maxRecording, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.stop() }
            }
        case .recording where !tabRecording:
            autoStop?.invalidate()
            fail("Recording stopped in ChatGPT")
        default:
            break
        }
    }

    func checkHealth() {
        guard connected else { return }
        bridge.send(["cmd": "health"])
    }

    /// Runs a fix in Chrome. The extension reports health again after reloading.
    func apply(_ fix: Health.Fix) {
        bridge.send(["cmd": fix == .showTab ? "showTab" : "reloadTab"])
    }

    /// Pastes the newest transcript again into the last app that was in front.
    func repasteLast() {
        guard let text = store.entries.first?.text else { return fail("No transcript to paste") }
        if case .idle = state {} else if case .failed = state {} else { return }
        showFlash(.pasted, for: 1.2)
        Paster.paste(text, into: Paster.lastExternalApp, restore: Prefs.restoreClipboard)
    }

    /// Islands on the built-in notch display, and on every other display when that setting is on.
    private var islandConfig: [Bool] = []
    private func syncNotches() {
        let want = Prefs.notchIsland
            ? NSScreen.screens.filter { Prefs.islandOnExternal || NotchGeometry.rect(of: $0) != nil } : []
        let config = [Prefs.notchIsland, Prefs.islandOnExternal]
        if config != islandConfig || notches.count != want.count {
            islandConfig = config
            notches = want.map { NotchWindow(controller: self, screen: $0) }
        }
        updateIsland()
    }

    /// The bottom pill steps aside when the display under the mouse has an island.
    private func updateIsland() {
        let s = NotchGeometry.screenUnderMouse()
        let on = notches.contains { $0.screen == s }
        if islandActive != on { islandActive = on }
    }

    /// Pastes a history entry into the last app that was in front.
    func paste(_ text: String) {
        if case .idle = state {} else if case .failed = state {} else { return }
        showFlash(.pasted, for: 1.6)
        Paster.paste(text, into: Paster.lastExternalApp, restore: Prefs.restoreClipboard)
    }

    func copy(_ text: String) {
        showFlash(.copied, for: 1.2)
        Paster.copy(text)
    }

    func start() {
        guard connected else { return fail("Chrome extension not connected") }
        let front = NSWorkspace.shared.frontmostApplication
        targetApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front
        pendingStop = false
        flash = nil
        overlay?.reposition()
        updateIsland()
        openingTab = false
        state = .starting
        sid = UUID().uuidString
        bridge.send(["cmd": "start", "sid": sid])
    }

    func stop() {
        if state == .starting { pendingStop = true; return }
        guard case .recording = state else { return }
        autoStop?.invalidate()
        meter.stop()
        state = .transcribing
        Prefs.play("Pop")
        bridge.send(["cmd": "stop", "sid": sid])
    }

    /// Esc: drop everything now. The extension discards the recording in the background,
    /// and any late result is ignored because the session id changes.
    /// `force` cancels while transcribing even when the Esc setting is off (the panel button).
    func cancel(force: Bool = false) {
        switch state {
        case .starting, .recording:
            bridge.send(["cmd": "cancel", "sid": sid])
        case .transcribing:
            guard force || Prefs.escDuringTranscribing else { return }
        default:
            return
        }
        sid = ""
        autoStop?.invalidate()
        meter.stop()
        pendingStop = false
        openingTab = false
        flash = nil
        state = .idle
    }

    private func fail(_ msg: String) {
        meter.stop()
        Prefs.play("Basso")
        showFlash(.error(msg), for: 3.5)
        state = .failed(msg)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if case .failed = self?.state { self?.state = .idle }
        }
    }

    // MARK: extension events

    private func handle(_ m: [String: Any]) {
        let event = m["event"] as? String
        if let s = m["sid"] as? String, s != sid { return }
        if m["sid"] == nil, !["hello", "hotkey", "ping", "health"].contains(event ?? "") { return }
        switch event {
        case "hello":
            connected = true
        case "hotkey":
            toggle()
        case "health":
            let h = Health(tab: m["tab"] as? Bool ?? false, ready: m["ready"] as? Bool ?? false,
                           loggedIn: m["loggedIn"] as? Bool ?? false, mic: m["mic"] as? Bool ?? false)
            if h != health { health = h }  // redraw the panel only on change
            reconcile(tabRecording: m["recording"] as? Bool, ready: m["ready"] as? Bool ?? false)
        case "opening":
            openingTab = true
        case "recording":
            openingTab = false
            meter.start()
            startedAt = Date()
            state = .recording(since: startedAt!)
            Prefs.play("Tink")
            autoStop = Timer.scheduledTimer(withTimeInterval: Prefs.maxRecording, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.stop() }
            }
            if pendingStop { stop() }
        case "transcribing":
            meter.stop()
            state = .transcribing
            // Safety net only: the extension waits for ChatGPT and gives up after 5 minutes.
            let waiting = sid
            DispatchQueue.main.asyncAfter(deadline: .now() + 330) { [weak self] in
                guard let self, self.state == .transcribing, self.sid == waiting else { return }
                self.sid = ""
                self.fail("No transcript from ChatGPT")
            }
        case "done":
            let raw = (m["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let text = Replacements.processTranscript(
                raw,
                rules: RuleStore.shared.rules,
                removeFillers: Prefs.removeFillerWords
            )
            let secs = startedAt.map { Date().timeIntervalSince($0) } ?? 0
            guard !text.isEmpty else { return fail("No speech detected") }
            store.add(Entry(id: UUID(), date: Date(), text: text, seconds: secs,
                            app: targetApp?.localizedName ?? "Unknown",
                            bundleID: targetApp?.bundleIdentifier))
            state = .idle
            if Prefs.autoPaste {
                showFlash(.pasted, for: 1.8)
                Paster.paste(text, into: targetApp, restore: Prefs.restoreClipboard)
            } else {
                showFlash(.copied, for: 1.2)
                Paster.copy(text)
            }
        case "cancelled":
            state = .idle
        case "error":
            autoStop?.invalidate()
            fail(m["message"] as? String ?? "Unknown error")
        default:
            break
        }
    }

    /// Waveform with a warning badge when offline; plain waveform if this macOS lacks the symbol.
    static let offlineIcon = NSImage(systemSymbolName: "waveform.badge.exclamationmark", accessibilityDescription: nil) != nil
        ? "waveform.badge.exclamationmark" : "waveform"

    var menuIcon: String {
        switch state {
        case .idle: return connected ? "waveform" : Controller.offlineIcon
        case .starting, .recording: return "record.circle.fill"
        case .transcribing: return "ellipsis.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }
}
