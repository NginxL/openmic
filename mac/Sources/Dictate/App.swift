import SwiftUI

@main
struct DictateApp: App {
    @StateObject private var store: Store
    @StateObject private var ctl: Controller

    init() {
        let s = Store()
        _store = StateObject(wrappedValue: s)
        _ctl = StateObject(wrappedValue: Controller(store: s))
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView().environmentObject(store).environmentObject(ctl)
        } label: {
            Image(systemName: ctl.menuIcon)
        }
        .menuBarExtraStyle(.window)

        Window("Dictation history", id: "history") {
            HistoryView().environmentObject(store)
        }
    }
}
