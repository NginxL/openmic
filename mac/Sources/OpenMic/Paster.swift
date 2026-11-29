import AppKit

/// Puts text on the clipboard and pastes it into the app that was in front when recording began.
enum Paster {
    /// The last app other than OpenMic that was in front. Menu bar and History clicks paste here.
    @MainActor static private(set) var lastExternalApp: NSRunningApplication?
    private static var observer: Any?

    @MainActor static func trackFrontmostApp() {
        let mine = Bundle.main.bundleIdentifier
        if let f = NSWorkspace.shared.frontmostApplication, f.bundleIdentifier != mine { lastExternalApp = f }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { n in
            guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier != mine else { return }
            MainActor.assumeIsolated { lastExternalApp = app }
        }
    }

    static func paste(_ text: String, into app: NSRunningApplication?, restore: Bool) {
        let pb = NSPasteboard.general
        let previous = pb.string(forType: .string)
        pb.clearContents()
        pb.setString(text, forType: .string)
        if let app, app != NSWorkspace.shared.frontmostApplication {
            app.activate()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            cmdV()
            guard restore, let previous else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if pb.string(forType: .string) == text {
                    pb.clearContents()
                    pb.setString(previous, forType: .string)
                }
            }
        }
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private static func cmdV() {
        let src = CGEventSource(stateID: .combinedSessionState)
        let v: CGKeyCode = 9
        let down = CGEvent(keyboardEventSource: src, virtualKey: v, keyDown: true)
        let up = CGEvent(keyboardEventSource: src, virtualKey: v, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
