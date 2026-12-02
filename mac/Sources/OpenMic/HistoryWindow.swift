import AppKit
import SwiftUI

/// AppKit-owned History window, so it can be opened from anywhere:
/// the panel, a click on the app icon, or a second launch.
@MainActor
final class HistoryWindow: NSObject, NSWindowDelegate {
    static let shared = HistoryWindow()
    /// Default width. The compact layout is designed for it.
    static let width: CGFloat = 1000
    var store: Store?
    var ctl: Controller?
    private var window: NSWindow?

    /// Opens the window. With `settings`, it opens on that settings page.
    func show(settings: SettingsPage? = nil) {
        guard let store, let ctl else { return }
        if let settings { MainNav.shared.page = settings }
        if window == nil {
            let host = NSHostingController(rootView: HistoryView().environmentObject(store).environmentObject(ctl))
            host.sceneBridgingOptions = [.toolbars, .title]
            let w = NSWindow(contentViewController: host)
            w.title = "OpenMic"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.setContentSize(NSSize(width: HistoryWindow.width, height: 800))
            w.contentMinSize = NSSize(width: 760, height: 560)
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
    static let showNote = Notification.Name("local.openmic.show-history")

    private var launchedAtLogin = false

    /// The launch Apple event is only readable before launching finishes.
    func applicationWillFinishLaunching(_ notification: Notification) {
        let e = NSAppleEventManager.shared().currentAppleEvent
        launchedAtLogin = e?.eventID == kAEOpenApplication
            && e?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A launch from the Dock, Finder or Spotlight opens the window at once.
        // A launch at login stays quietly in the menu bar.
        if !launchedAtLogin, Snapshots.dir == nil {
            Task { @MainActor in
                if OnboardingWindow.done { HistoryWindow.shared.show() } else { OnboardingWindow.shared.show() }
            }
        }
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
