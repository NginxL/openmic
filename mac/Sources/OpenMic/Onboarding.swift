import AppKit
import SwiftUI

/// The Chrome extension ships inside the app. It is copied to a fixed folder so Chrome
/// keeps the same extension ID across app updates.
enum ExtensionFiles {
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/openmic/Chrome Extension")
    static var bundled: URL? { Bundle.main.resourceURL?.appendingPathComponent("extension") }

    private static func version(_ dir: URL) -> String? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent("manifest.json")),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["version"] as? String
    }

    /// Copies the bundled extension when the folder is missing or holds another version.
    /// Returns true when files changed.
    @discardableResult
    static func sync() -> Bool {
        guard let src = bundled, FileManager.default.fileExists(atPath: src.path) else { return false }
        if version(folder) == version(src) { return false }
        let fm = FileManager.default
        try? fm.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.removeItem(at: folder)
        return (try? fm.copyItem(at: src, to: folder)) != nil
    }

    static func reveal() {
        sync()
        NSWorkspace.shared.activateFileViewerSelecting([folder])
    }
}

enum Chrome {
    static let id = "com.google.Chrome"
    static var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }
    static var installed: Bool { url != nil }

    /// Chrome refuses chrome:// links from other apps, so this asks Chrome over AppleScript.
    /// macOS asks the user once. If they decline, the link is copied for pasting instead.
    /// Returns false when the user has to paste it.
    @discardableResult
    static func openInternal(_ link: String) -> Bool {
        let src = "tell application \"Google Chrome\"\nactivate\nif (count of windows) = 0 then make new window\ntell front window to make new tab with properties {URL:\"\(link)\"}\nend tell"
        var err: NSDictionary?
        NSAppleScript(source: src)?.executeAndReturnError(&err)
        guard err != nil else { return true }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
        open("about:blank")
        return false
    }

    static func open(_ link: String) {
        guard let app = url, let u = URL(string: link) else { return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.open([u], withApplicationAt: app, configuration: cfg)
    }
}

/// First-run setup window. Each step checks itself from live app state.
@MainActor
final class OnboardingWindow: NSObject, NSWindowDelegate {
    static let shared = OnboardingWindow()
    static let doneKey = "onboarded"
    static var done: Bool {
        get { UserDefaults.standard.bool(forKey: doneKey) }
        set { UserDefaults.standard.set(newValue, forKey: doneKey) }
    }
    var ctl: Controller?
    private var window: NSWindow?

    func show() {
        guard let ctl else { return }
        if window == nil {
            let host = NSHostingController(rootView: OnboardingView(close: { [weak self] in self?.finish() })
                .environmentObject(ctl).environmentObject(ctl.store))
            let w = NSWindow(contentViewController: host)
            w.title = "Set up OpenMic"
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func finish() {
        OnboardingWindow.done = true
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

struct OnboardingView: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var store: Store
    let close: () -> Void
    @State private var startCount: Int?
    @State private var pasteHint = false

    private var extensionDone: Bool { ctl.connected }
    private var chatDone: Bool { ctl.connected && ctl.health != nil && ctl.health?.problem == nil }
    private var triedDone: Bool { startCount.map { store.entries.count > $0 } ?? false }
    private var steps: [Bool] { [ctl.axTrusted, extensionDone, chatDone, triedDone] }
    private var current: Int { steps.firstIndex(of: false) ?? steps.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                AppGlyph(size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Welcome to OpenMic").font(.system(size: 20, weight: .semibold))
                    Text("Four quick steps. Each one turns green on its own.").foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 20)

            VStack(spacing: 10) {
                StepRow(n: 1, title: "Allow keyboard and paste access", done: steps[0], active: current == 0,
                        detail: "OpenMic needs Accessibility to hear the dictation key and to paste. Turn on OpenMic in the list that opens.") {
                    Button("Open Accessibility settings") {
                        ctl.requestAccessibility()
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }.buttonStyle(.borderedProminent)
                }

                StepRow(n: 2, title: "Add the Chrome extension", done: steps[1], active: current == 1,
                        detail: extensionDetail) {
                    if Chrome.installed {
                        HStack {
                            Button("Open Chrome extensions") { pasteHint = !Chrome.openInternal("chrome://extensions") }.buttonStyle(.borderedProminent)
                            Button("Show extension folder") { ExtensionFiles.reveal() }
                        }
                    } else {
                        Button("Get Google Chrome") { NSWorkspace.shared.open(URL(string: "https://www.google.com/chrome/")!) }
                            .buttonStyle(.borderedProminent)
                    }
                }

                StepRow(n: 3, title: "Open ChatGPT and allow the mic", done: steps[2], active: current == 2,
                        detail: chatDetail) {
                    Button("Open ChatGPT in Chrome") {
                        if ctl.connected { ctl.apply(.openTab) } else { Chrome.open("https://chatgpt.com") }
                    }.buttonStyle(.borderedProminent)
                }

                StepRow(n: 4, title: "Try it", done: steps[3], active: current == 3,
                        detail: "Click into any text field, tap \(Prefs.hotkey.short), say \"Hello from OpenMic\", then tap it again.") {
                    EmptyView()
                }
            }

            HStack {
                Text("You can reopen this from the menu bar panel.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(current == steps.count ? "Start using OpenMic" : "Finish later", action: close)
                    .buttonStyle(.borderedProminent)
                    .tint(current == steps.count ? .accentColor : .secondary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 20)
        }
        .padding(28)
        .frame(width: 560)
        .onAppear {
            startCount = store.entries.count
            ExtensionFiles.sync()
        }
        // Health is otherwise polled only around dictations.
        .onReceive(Timer.publish(every: 3, on: .main, in: .common).autoconnect()) { _ in
            if ctl.connected && !chatDone { ctl.checkHealth() }
        }
    }

    private var extensionDetail: String {
        guard Chrome.installed else { return "OpenMic works through Google Chrome. Install it, then come back." }
        if pasteHint { return "Chrome did not open the page. The address is copied: click Chrome's address bar, paste and press Return. Then turn on Developer mode at the top right and drag the \"Chrome Extension\" folder from the Finder window onto the page." }
        return "On the extensions page, turn on Developer mode at the top right. Then drag the \"Chrome Extension\" folder from the Finder window onto the page."
    }

    private var chatDetail: String {
        if let p = ctl.health?.problem { return p.message }
        return "Log in to chatgpt.com, click the mic in the message box once and choose Always allow. Keep the tab open, it can sit in the background."
    }
}

private struct StepRow<Action: View>: View {
    let n: Int
    let title: String
    let done: Bool
    let active: Bool
    let detail: String
    @ViewBuilder let action: () -> Action

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(done ? Color.green : (active ? Color.accentColor : Color.secondary.opacity(0.25)))
                if done {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(n)").font(.system(size: 12, weight: .semibold)).foregroundStyle(active ? .white : .secondary)
                }
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 14, weight: .semibold))
                if active {
                    Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    action().padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(active ? Color.primary.opacity(0.06) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Color.primary.opacity(active ? 0.12 : 0.06)))
        .opacity(done || active ? 1 : 0.6)
        .animation(.easeInOut(duration: 0.2), value: done)
        .animation(.easeInOut(duration: 0.2), value: active)
    }
}
