import SwiftUI

@main
struct DictateApp: App {
    @StateObject private var store: Store
    @StateObject private var ctl: Controller

    init() {
        Prefs.register()
        let s = Store()
        _store = StateObject(wrappedValue: s)
        _ctl = StateObject(wrappedValue: Controller(store: s))
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView().environmentObject(store).environmentObject(ctl).environmentObject(ctl.meter)
        } label: {
            Image(systemName: ctl.menuIcon)
        }
        .menuBarExtraStyle(.window)

        Window("History", id: "history") {
            HistoryView().environmentObject(store)
        }
        .defaultSize(width: 720, height: 600)

        Settings {
            SettingsView().environmentObject(store).environmentObject(ctl)
        }
    }
}
