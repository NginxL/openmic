import AppKit
import ApplicationServices

/// Dictation state machine: hotkey in, extension commands out, paste and history at the end.
@MainActor
final class Controller: ObservableObject {
    enum State: Equatable {
        case idle, starting, recording(since: Date), transcribing
        case failed(String)
    }

    /// Recordings stop on their own after this many seconds.
    static let maxRecording: TimeInterval = 240
    /// A press held longer than this is push-to-talk: releasing it stops.
    static let holdThreshold: TimeInterval = 0.4

    @Published var state: State = .idle { didSet { syncPill() } }
    @Published var connected = false
    @Published var axTrusted = AXIsProcessTrusted()
    @Published private(set) var pillPhase: PillPhase?
    /// The extension is loading a fresh ChatGPT tab before it can record.
    @Published private(set) var openingTab = false { didSet { syncPill() } }

    let meter = AudioMeter()
    private let store: Store
    private let bridge = Bridge()
    private let hotkey = Hotkey()
    private var overlay: OverlayWindow?
    private var targetApp: NSRunningApplication?
    private var startedAt: Date?
    private var startedByThisPress = false
    private var pendingStop = false
    private var autoStop: Timer?
    private var flash: PillPhase? { didSet { syncPill() } }
    private var flashToken = UUID()

    init(store: Store) {
        self.store = store
        DispatchQueue.main.async { [weak self] in self?.boot() }
    }

    private func boot() {
        overlay = OverlayWindow(controller: self)

        bridge.onConnectionChange = { [weak self] up in self?.connected = up }
        bridge.onMessage = { [weak self] m in self?.handle(m) }
        bridge.start()

        hotkey.onDown = { [weak self] in self?.keyDown() }
        hotkey.onUp = { [weak self] held in self?.keyUp(held) }
        hotkey.onChord = { [weak self] in self?.chord() }
        hotkey.onEscape = { [weak self] in self?.cancel() }
        hotkey.start()

        if !axTrusted { requestAccessibility() }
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

    // MARK: pill

    private func syncPill() {
        switch state {
        case .starting: pillPhase = .connecting(openingTab ? "Opening ChatGPT" : "Connecting")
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
        case .transcribing: break
        }
    }

    func start() {
        guard connected else { return fail("Chrome extension not connected") }
        let front = NSWorkspace.shared.frontmostApplication
        targetApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front
        pendingStop = false
        flash = nil
        overlay?.reposition()
        openingTab = false
        state = .starting
        bridge.send(["cmd": "start"])
    }

    func stop() {
        if state == .starting { pendingStop = true; return }
        guard case .recording = state else { return }
        autoStop?.invalidate()
        meter.stop()
        state = .transcribing
        NSSound(named: "Pop")?.play()
        bridge.send(["cmd": "stop"])
    }

    func cancel() {
        switch state {
        case .starting, .recording:
            autoStop?.invalidate()
            meter.stop()
            state = .transcribing
            bridge.send(["cmd": "cancel"])
        default: break
        }
    }

    private func fail(_ msg: String) {
        meter.stop()
        NSSound(named: "Basso")?.play()
        showFlash(.error(msg), for: 3.5)
        state = .failed(msg)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            if case .failed = self?.state { self?.state = .idle }
        }
    }

    // MARK: extension events

    private func handle(_ m: [String: Any]) {
        switch m["event"] as? String {
        case "hello":
            connected = true
        case "hotkey":
            toggle()
        case "opening":
            openingTab = true
        case "recording":
            openingTab = false
            meter.start()
            startedAt = Date()
            state = .recording(since: startedAt!)
            NSSound(named: "Tink")?.play()
            autoStop = Timer.scheduledTimer(withTimeInterval: Controller.maxRecording, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.stop() }
            }
            if pendingStop { stop() }
        case "transcribing":
            meter.stop()
            state = .transcribing
        case "done":
            let text = (m["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let secs = startedAt.map { Date().timeIntervalSince($0) } ?? 0
            guard !text.isEmpty else { return fail("Empty transcript") }
            store.add(Entry(id: UUID(), date: Date(), text: text, seconds: secs,
                            app: targetApp?.localizedName ?? "Unknown",
                            bundleID: targetApp?.bundleIdentifier))
            showFlash(.pasted, for: 1.2)
            state = .idle
            Paster.paste(text, into: targetApp)
        case "cancelled":
            state = .idle
        case "error":
            autoStop?.invalidate()
            fail(m["message"] as? String ?? "Unknown error")
        default:
            break
        }
    }

    var menuIcon: String {
        switch state {
        case .idle: return connected ? "waveform" : "mic.slash"
        case .starting, .recording: return "record.circle.fill"
        case .transcribing: return "ellipsis.circle"
        case .failed: return "exclamationmark.triangle"
        }
    }
}
