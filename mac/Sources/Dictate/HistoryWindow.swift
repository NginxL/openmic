import AppKit
import SwiftUI

/// AppKit-owned History window, so it can be opened from anywhere:
/// the panel, a click on the app icon, or a second launch.
@MainActor
final class HistoryWindow: NSObject, NSWindowDelegate {
    static let shared = HistoryWindow()
    static let width: CGFloat = 1000
    var store: Store?
    private var window: NSWindow?

    func show() {
        guard let store else { return }
        if window == nil {
            let host = NSHostingController(rootView: HistoryView().environmentObject(store))
            host.sceneBridgingOptions = [.toolbars, .title]
            let w = NSWindow(contentViewController: host)
            w.title = "Dictate"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.setContentSize(NSSize(width: HistoryWindow.width, height: 800))
            // Fixed width like System Settings: only the height changes, and no full screen yet.
            w.contentMinSize = NSSize(width: HistoryWindow.width, height: 560)
            w.contentMaxSize = NSSize(width: HistoryWindow.width, height: .greatestFiniteMagnitude)
            w.collectionBehavior.insert(.fullScreenNone)
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            w.setFrameAutosaveName("Dashboard")
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

/// Opens History when the app is launched again or its icon is clicked.
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let showNote = Notification.Name("local.chatgpt-dictate.show-history")

    func applicationDidFinishLaunching(_ notification: Notification) {
        DistributedNotificationCenter.default().addObserver(forName: AppDelegate.showNote, object: nil, queue: .main) { _ in
            Task { @MainActor in HistoryWindow.shared.show() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Task { @MainActor in HistoryWindow.shared.show() }
        return false
    }

    /// Quits this copy if another one already runs, after asking it to show History.
    static func handOffIfRunning() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        guard let other = others.first else { return }
        DistributedNotificationCenter.default().postNotificationName(showNote, object: nil, userInfo: nil, deliverImmediately: true)
        other.activate()
        exit(0)
    }
}
