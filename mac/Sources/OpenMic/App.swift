import SwiftUI

@main
struct OpenMicApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store: Store
    @StateObject private var ctl: Controller

    init() {
        if Snapshots.dir == nil { AppDelegate.handOffIfRunning() }
        Migration.run()
        Prefs.register()
        let s = Store()
        _store = StateObject(wrappedValue: s)
        HistoryWindow.shared.store = s
        let c = Controller(store: s)
        HistoryWindow.shared.ctl = c
        _ctl = StateObject(wrappedValue: c)
        OnboardingWindow.shared.ctl = c
        // People who already dictated set up before this window existed.
        if !s.entries.isEmpty { OnboardingWindow.done = true }
        ExtensionFiles.sync()
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView().environmentObject(store).environmentObject(ctl).environmentObject(ctl.meter)
        } label: {
            Image(systemName: ctl.menuIcon)
        }
        .menuBarExtraStyle(.window)
        .commands {
            ZoomCommands()
            // Settings live in the main window. ⌘, opens them there.
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { HistoryWindow.shared.show(settings: .general) }
                    .keyboardShortcut(",")
            }
        }
    }
}
