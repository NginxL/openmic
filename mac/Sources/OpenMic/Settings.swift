import AppKit
import ServiceManagement
import SwiftUI

/// UserDefaults keys and defaults. Views use @AppStorage with these keys; the controller reads `Prefs`.
enum Key {
    static let appearance = "appearance"          // system | light | dark
    static let hotkey = "hotkey"                  // rightOption | rightCommand | fn
    static let sounds = "sounds"
    static let showPill = "showPill"
    static let showStartingPill = "showStartingPill"
    static let notchIsland = "notchIsland"
    static let pillWithIsland = "pillWithIsland"
    static let islandOnExternal = "islandOnExternal"
    static let pillPosition = "pillPosition"
    static let autoPaste = "autoPaste"
    static let restoreClipboard = "restoreClipboard"
    static let maxMinutes = "maxMinutes"
    static let retentionDays = "retentionDays"    // 0 = keep forever
    static let escDuringTranscribing = "escDuringTranscribing"
    static let enterStops = "enterStops"
}

enum Prefs {
    static let d = UserDefaults.standard

    /// Settings that Restore defaults resets. History retention and launch at login are not included.
    static let generalKeys = [
        Key.appearance, Key.hotkey, Key.sounds, Key.showPill, Key.showStartingPill, Key.pillPosition,
        Key.notchIsland, Key.pillWithIsland, Key.islandOnExternal,
        Key.autoPaste, Key.restoreClipboard, Key.maxMinutes, Key.escDuringTranscribing, Key.enterStops,
    ]

    static func restoreGeneralDefaults() {
        generalKeys.forEach(d.removeObject(forKey:))
        applyAppearance()
    }
    static func register() {
        d.register(defaults: [
            Key.appearance: "system", Key.hotkey: "rightOption", Key.sounds: true, Key.showPill: true, Key.showStartingPill: false, Key.notchIsland: false, Key.pillPosition: "bottom", Key.pillWithIsland: false, Key.islandOnExternal: false,
            Key.autoPaste: true, Key.restoreClipboard: true, Key.maxMinutes: 4, Key.retentionDays: 0, Key.escDuringTranscribing: false, Key.enterStops: false,
        ])
    }
    static var sounds: Bool { d.bool(forKey: Key.sounds) }
    static var showPill: Bool { d.bool(forKey: Key.showPill) }
    static var showStartingPill: Bool { d.bool(forKey: Key.showStartingPill) }
    static var notchIsland: Bool { d.bool(forKey: Key.notchIsland) }
    static var pillWithIsland: Bool { d.bool(forKey: Key.pillWithIsland) }
    static var islandOnExternal: Bool { d.bool(forKey: Key.islandOnExternal) }
    static var pillPosition: String { d.string(forKey: Key.pillPosition) ?? "bottom" }
    static var autoPaste: Bool { d.bool(forKey: Key.autoPaste) }
    static var restoreClipboard: Bool { d.bool(forKey: Key.restoreClipboard) }
    static var maxRecording: TimeInterval { TimeInterval(max(1, d.integer(forKey: Key.maxMinutes)) * 60) }
    static var escDuringTranscribing: Bool { d.bool(forKey: Key.escDuringTranscribing) }
    static var enterStops: Bool { d.bool(forKey: Key.enterStops) }
    static var retentionDays: Int { d.integer(forKey: Key.retentionDays) }
    static var hotkey: HotkeyChoice { HotkeyChoice(rawValue: d.string(forKey: Key.hotkey) ?? "") ?? .rightOption }

    static func applyAppearance() {
        switch d.string(forKey: Key.appearance) {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }

    static func play(_ name: String) {
        if sounds { NSSound(named: name)?.play() }
    }
}

enum HotkeyChoice: String, CaseIterable, Identifiable {
    case rightOption, rightCommand, fn
    var id: String { rawValue }
    var label: String {
        switch self {
        case .rightOption: return "Right Option ⌥"
        case .rightCommand: return "Right Command ⌘"
        case .fn: return "Fn 🌐"
        }
    }
    var short: String {
        switch self {
        case .rightOption: return "Right ⌥"
        case .rightCommand: return "Right ⌘"
        case .fn: return "Fn"
        }
    }
    var keyCode: UInt16 {
        switch self {
        case .rightOption: return 61
        case .rightCommand: return 54
        case .fn: return 63
        }
    }
    var flag: NSEvent.ModifierFlags {
        switch self {
        case .rightOption: return .option
        case .rightCommand: return .command
        case .fn: return .function
        }
    }
}

// MARK: - Settings pages

/// Settings categories, shown in the main window's sidebar in place of the app list.
enum SettingsPage: String, CaseIterable, Identifiable {
    case general, dictation, indicators, output, dictionary, history, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .dictation: return "Dictation"
        case .indicators: return "Sounds & indicators"
        case .output: return "Output"
        case .dictionary: return "Dictionary"
        case .history: return "History"
        case .about: return "About"
        }
    }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .dictation: return "keyboard"
        case .indicators: return "capsule"
        case .output: return "doc.on.clipboard"
        case .dictionary: return "character.book.closed"
        case .history: return "clock.arrow.circlepath"
        case .about: return "info.circle"
        }
    }

    @ViewBuilder var view: some View {
        switch self {
        case .general: GeneralPane()
        case .dictation: DictationPane()
        case .indicators: IndicatorsPane()
        case .output: OutputPane()
        case .dictionary: DictionaryPane()
        case .history: HistoryPane()
        case .about: AboutPane()
        }
    }
}

/// Which screen the main window shows. nil is the dashboard.
@MainActor
final class MainNav: ObservableObject {
    static let shared = MainNav()
    @Published var page: SettingsPage?
}

/// Settings mode of the main window: categories on the left, the chosen page on the right.
/// The sidebar shows at every window width, since settings pages need less room than history.
struct SettingsScreen: View {
    @ObservedObject private var nav = MainNav.shared

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 250)
            Divider()
            if let page = nav.page {
                // Left-aligned under a page title, like the dashboard. Width capped so rows stay readable.
                VStack(alignment: .leading, spacing: 0) {
                    Text(page.title).font(.system(size: 26, weight: .bold))
                        .padding(.horizontal, 32).padding(.top, 24)
                    page.view
                        .font(.system(size: 14))
                        .controlSize(.large)
                        .scrollContentBackground(.hidden)
                        .contentMargins(.horizontal, 12, for: .scrollContent)
                }
                .frame(maxWidth: 820, maxHeight: .infinity, alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(page)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            SidebarRow(title: "Dashboard", on: false) {
                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            } action: { nav.page = nil }
            .help("Back to the dashboard")
            Text("Settings").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 10).padding(.top, 16).padding(.bottom, 4)
            ForEach(SettingsPage.allCases) { p in
                SidebarRow(title: p.title, on: nav.page == p) {
                    Image(systemName: p.symbol).font(.system(size: 13)).foregroundStyle(nav.page == p ? .primary : .secondary)
                } action: { nav.page = p }
            }
            Spacer()
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .background(Color.primary.opacity(0.025))
    }
}

/// One row in either sidebar: icon, title, optional count.
struct SidebarRow<Icon: View>: View {
    let title: String
    var count: Int?
    let on: Bool
    @ViewBuilder let icon: () -> Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon().frame(width: 20)
                Text(title).font(.system(size: 13, weight: on ? .semibold : .regular)).lineLimit(1)
                Spacer()
                if let count {
                    Text("\(count)").font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(on ? Brand.violet.opacity(0.22) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct GeneralPane: View {
    @EnvironmentObject var ctl: Controller
    @AppStorage(Key.appearance) private var appearance = "system"
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var pinnedID = UserDefaults.standard.string(forKey: Bridge.pinKey)?
        .replacingOccurrences(of: "chrome-extension://", with: "") ?? "None"

    var body: some View {
        Form {
            Section {
                Picker("Appearance", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                .onChange(of: appearance) { Prefs.applyAppearance() }
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLogin(on) }
                if let loginError { Text(loginError).font(.caption).foregroundStyle(.orange) }
            }
            Section("Connection and permissions") {
                LabeledContent("Accessibility") {
                    if ctl.axTrusted {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Grant") { ctl.requestAccessibility() }
                    }
                }
                LabeledContent("Chrome extension") {
                    Label(ctl.connected ? "Connected" : "Offline", systemImage: ctl.connected ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(ctl.connected ? .green : .secondary)
                }
                LabeledContent("Trusted extension") {
                    HStack {
                        Text(pinnedID).font(.caption.monospaced()).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                        Button("Reset") {
                            UserDefaults.standard.removeObject(forKey: Bridge.pinKey)
                            pinnedID = "None"
                        }
                        .controlSize(.small)
                        .help("Use after reinstalling the extension. The next extension to connect is trusted.")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Could not change login item: \(error.localizedDescription)"
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

struct DictationPane: View {
    @AppStorage(Key.hotkey) private var hotkey = HotkeyChoice.rightOption.rawValue
    @AppStorage(Key.maxMinutes) private var maxMinutes = 4
    @AppStorage(Key.escDuringTranscribing) private var escDuringTranscribing = false
    @AppStorage(Key.enterStops) private var enterStops = false

    var body: some View {
        Form {
            Section("Hotkey") {
                Picker("Dictation key", selection: $hotkey) {
                    ForEach(HotkeyChoice.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Text("Tap to start and stop. Hold to talk, release to stop. Esc cancels. Shift + the key pastes the last transcript again.")
                    .font(.caption).foregroundStyle(.secondary)
                if hotkey == HotkeyChoice.fn.rawValue {
                    Text("Set System Settings › Keyboard › “Press 🌐 key to” to “Do Nothing”, or Fn also opens the emoji picker.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Section("Recording") {
                Picker("Stop automatically after", selection: $maxMinutes) {
                    ForEach([1, 2, 4, 8], id: \.self) { Text("\($0) min").tag($0) }
                }
                Toggle(isOn: $enterStops) {
                    Text("Enter stops and pastes")
                    Text("While recording, Return stops and pastes the transcript. Return does not reach the app you are typing in.")
                }
                Toggle(isOn: $escDuringTranscribing) {
                    Text("Esc also cancels while transcribing")
                    Text("Esc always cancels a recording. With this on, it also throws away a transcript that is still on its way.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct IndicatorsPane: View {
    @AppStorage(Key.sounds) private var sounds = true
    @AppStorage(Key.showPill) private var showPill = true
    @AppStorage(Key.showStartingPill) private var showStartingPill = false
    @AppStorage(Key.pillPosition) private var pillPosition = "bottom"
    @AppStorage(Key.notchIsland) private var notchIsland = false
    @AppStorage(Key.pillWithIsland) private var pillWithIsland = false
    @AppStorage(Key.islandOnExternal) private var islandOnExternal = false

    var body: some View {
        Form {
            Section {
                Toggle("Play sounds", isOn: $sounds)
            }
            Section("Floating pill") {
                Toggle("Show floating pill", isOn: $showPill)
                if showPill {
                    Picker("Position", selection: $pillPosition) {
                        Text("Bottom center").tag("bottom")
                        Text("Bottom left").tag("bottomLeft")
                        Text("Bottom right").tag("bottomRight")
                        Text("Top center").tag("top")
                    }
                    Toggle(isOn: $showStartingPill) {
                        Text("Show \"Starting mic\" before recording")
                        Text("Shows the pill while ChatGPT turns on the mic. Off: the pill appears once you can speak.")
                    }
                }
            }
            Section {
                Toggle(isOn: $notchIsland) {
                    HStack(spacing: 8) {
                        Text("Show status in the notch")
                        Text("EXPERIMENTAL")
                            .font(.system(size: 9, weight: .bold)).tracking(0.6)
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.orange.opacity(0.15)))
                    }
                }
                if notchIsland {
                    Toggle(isOn: $islandOnExternal) {
                        Text("Also use a notch on external displays")
                        Text("Adds a notch-style island at the top center of other displays.")
                    }
                    Toggle(isOn: $pillWithIsland) {
                        Text("Also show the pill while recording")
                        Text("Useful on big screens where the top edge is out of view.")
                    }
                }
            } header: {
                Text("Notch")
            } footer: {
                Text(notchIsland ? "Displays without the notch show the pill."
                                 : "Shows recording status around the MacBook notch instead of the pill.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct OutputPane: View {
    @AppStorage(Key.autoPaste) private var autoPaste = true
    @AppStorage(Key.restoreClipboard) private var restoreClipboard = true

    var body: some View {
        Form {
            Section {
                Toggle("Paste into the active app", isOn: $autoPaste)
                Toggle(isOn: $restoreClipboard) {
                    Text("Restore my clipboard after pasting")
                    Text("OpenMic pastes through the clipboard. This puts back what you had copied before.")
                }
                    .disabled(!autoPaste)
            } footer: {
                Text(autoPaste ? "The transcript is typed where your cursor is." : "The transcript is only copied. Press ⌘V to paste.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct DictionaryPane: View {
    @ObservedObject private var store = RuleStore.shared

    var body: some View {
        Form {
            Section {
                ForEach($store.rules) { $rule in
                    HStack(alignment: .top) {
                        TextField("When I say", text: $rule.from).labelsHidden().frame(width: 180)
                        Image(systemName: "arrow.right").foregroundStyle(.secondary).padding(.top, 3)
                        TextField("Type", text: $rule.to, axis: .vertical).labelsHidden().lineLimit(1...4)
                        Button {
                            store.rules.removeAll { $0.id == rule.id }
                        } label: { Image(systemName: "minus.circle") }
                        .buttonStyle(.borderless).padding(.top, 3)
                    }
                }
                Button("Add") { store.rules.append(Rule(from: "", to: "")) }
            } header: {
                HStack {
                    Text("When I say").frame(width: 180, alignment: .leading)
                    Text("Type")
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fix words ChatGPT gets wrong: \"i phone\" → \"iPhone\".")
                    Text("Add shortcuts for text you type often: \"my email\" → your address.")
                    Text("Phrases match whole words, ignoring case, anywhere in a transcript. Say only the phrase to type just the replacement.")
                }
                .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct HistoryPane: View {
    @EnvironmentObject var store: Store
    @AppStorage(Key.retentionDays) private var retentionDays = 0

    var body: some View {
        Form {
            Section {
                Picker("Keep transcripts", selection: $retentionDays) {
                    Text("Forever").tag(0)
                    Text("1 day").tag(1)
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                }
                .onChange(of: retentionDays) { _, days in store.purge(olderThanDays: days) }
            } footer: {
                Text("Older transcripts are deleted automatically. To delete recent ones, use Clear above the history list.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                LabeledContent("Saved transcripts", value: "\(store.entries.count)")
                LabeledContent("Words", value: store.totalWords.formatted())
                HStack {
                    Spacer()
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutPane: View {
    @State private var confirmRestore = false

    var body: some View {
        VStack(spacing: 14) {
            AppGlyph(size: 64)
            VStack(spacing: 2) {
                Text("OpenMic").font(.title2.weight(.semibold))
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Restore default settings…") { confirmRestore = true }.padding(.top, 8)
            Text("History, the dictionary and launch at login stay as they are.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.top, 48)
        .frame(maxWidth: .infinity)
        .confirmationDialog("Restore all settings to their defaults?", isPresented: $confirmRestore) {
            Button("Restore defaults", role: .destructive) { Prefs.restoreGeneralDefaults() }
        } message: {
            Text("History, the dictionary and launch at login stay as they are.")
        }
    }
}
