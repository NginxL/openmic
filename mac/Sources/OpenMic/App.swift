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
        _ctl = StateObject(wrappedValue: Controller(store: s))
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView().environmentObject(store).environmentObject(ctl).environmentObject(ctl.meter)
        } label: {
            Image(systemName: ctl.menuIcon)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView().environmentObject(store).environmentObject(ctl)
        }
    }
}
