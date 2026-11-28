import AppKit

/// Puts text on the clipboard and pastes it into the app that was in front when recording began.
enum Paster {
    static func paste(_ text: String, into app: NSRunningApplication?) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        if let app, app != NSWorkspace.shared.frontmostApplication {
            app.activate()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { cmdV() }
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
