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
    static let removeFillerWords = "removeFillerWords"
    static let maxMinutes = "maxMinutes"
    static let retentionDays = "retentionDays"    // 0 = keep forever
    static let escDuringTranscribing = "escDuringTranscribing"
    static let enterStops = "enterStops"
    static let zoom = "zoom"                      // main window zoom, 1.0 = 100%
}

enum Prefs {
    static let d = UserDefaults.standard

    /// Settings that Restore defaults resets. History retention and launch at login are not included.
    static let generalKeys = [
        Key.appearance, Key.hotkey, Key.sounds, Key.showPill, Key.showStartingPill, Key.pillPosition,
        Key.notchIsland, Key.pillWithIsland, Key.islandOnExternal,
        Key.autoPaste, Key.restoreClipboard, Key.removeFillerWords, Key.maxMinutes, Key.escDuringTranscribing, Key.enterStops,
    ]

    static func restoreGeneralDefaults() {
        generalKeys.forEach(d.removeObject(forKey:))
        applyAppearance()
    }
    static func register() {
        d.register(defaults: [
            Key.appearance: "system", Key.hotkey: "rightOption", Key.sounds: true, Key.showPill: true, Key.showStartingPill: false, Key.notchIsland: false, Key.pillPosition: "bottom", Key.pillWithIsland: false, Key.islandOnExternal: false,
            Key.autoPaste: true, Key.restoreClipboard: true, Key.removeFillerWords: false, Key.maxMinutes: 4, Key.retentionDays: 0, Key.escDuringTranscribing: false, Key.enterStops: false,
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
    static var removeFillerWords: Bool { d.bool(forKey: Key.removeFillerWords) }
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
    case general, indicators, dictionary, history, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .indicators: return "Pill and notch"
        case .dictionary: return "Dictionary"
        case .history: return "History"
        case .about: return "About"
        }
    }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .indicators: return "capsule"
        case .dictionary: return "character.book.closed"
        case .history: return "clock.arrow.circlepath"
        case .about: return "info.circle"
        }
    }

    @ViewBuilder var view: some View {
        switch self {
        case .general: GeneralPane()
        case .indicators: IndicatorsPane()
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
    @ObservedObject private var zoom = Zoom.shared

    var body: some View {
        HStack(spacing: 0) {
            sidebar.zoomed(width: 250)
            Divider()
            if let page = nav.page {
                // Full width under a page title, like the history list.
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(page.title).appFont(size: 26, weight: .bold)
                        page.view
                    }
                    // A column up to 960pt (scaled by zoom), centered, with at least 48pt each side.
                    .frame(maxWidth: 960 * zoom.level, alignment: .leading)
                    .padding(.horizontal, 48).padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
                }
                .appFont(size: 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .id(page)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            SidebarRow(title: "Dashboard", on: false) {
                Image(systemName: "chevron.left").appFont(size: 12, weight: .semibold).foregroundStyle(.secondary)
            } action: { nav.page = nil }
            .help("Back to the dashboard")
            Text("Settings").appFont(size: 11, weight: .semibold).foregroundStyle(.secondary)
                .padding(.horizontal, 10).padding(.top, 16).padding(.bottom, 4)
            ForEach(SettingsPage.allCases) { p in
                SidebarRow(title: p.title, on: nav.page == p) {
                    Image(systemName: p.symbol).appFont(size: 13).foregroundStyle(nav.page == p ? .primary : .secondary)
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
                Text(title).appFont(size: 13, weight: on ? .semibold : .regular).lineLimit(1)
                Spacer()
                if let count {
                    Text("\(count)").appFont(size: 12).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(on ? Brand.violet.opacity(0.22) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings building blocks

/// A titled card of rows, full width. Used instead of a grouped Form, which caps its own width.
struct SettingsGroup<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).appFont(size: 15, weight: .semibold).padding(.leading, 4) }
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.06)))
            if let footer { Text(footer).appFont(size: 12).foregroundStyle(.secondary).padding(.leading, 4) }
        }
    }
}

/// One row: title and optional note on the left, the control on the right. `first` skips the divider above.
struct SettingsRow<Control: View>: View {
    let title: String
    var note: String?
    var noteColor: Color = .secondary
    var first = false
    @ViewBuilder let control: Control

    var body: some View {
        VStack(spacing: 0) {
            if !first { Divider().padding(.horizontal, 14) }
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                    if let note { Text(note).appFont(size: 12).foregroundStyle(noteColor).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 12)
                control
            }
            .padding(.horizontal, 16).padding(.vertical, 11)
        }
    }
}

extension SettingsRow where Control == AnyView {
    /// A row with a switch.
    static func toggle(_ title: String, note: String? = nil, first: Bool = false, isOn: Binding<Bool>) -> SettingsRow {
        SettingsRow(title: title, note: note, first: first) {
            AnyView(Toggle("", isOn: isOn).labelsHidden().toggleStyle(BrandSwitch()))
        }
    }
}

/// Everything people change often: the key, how a recording ends, where the text goes.
struct GeneralPane: View {
    @AppStorage(Key.hotkey) private var hotkey = HotkeyChoice.rightOption.rawValue
    @AppStorage(Key.maxMinutes) private var maxMinutes = 4
    @AppStorage(Key.escDuringTranscribing) private var escDuringTranscribing = false
    @AppStorage(Key.enterStops) private var enterStops = false
    @AppStorage(Key.autoPaste) private var autoPaste = true
    @AppStorage(Key.restoreClipboard) private var restoreClipboard = true
    @AppStorage(Key.removeFillerWords) private var removeFillerWords = false
    @AppStorage(Key.sounds) private var sounds = true
    @AppStorage(Key.appearance) private var appearance = "system"
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsGroup(title: "Dictation") {
                SettingsRow(title: "Dictation key",
                            note: hotkey == HotkeyChoice.fn.rawValue
                                ? "Set System Settings › Keyboard › “Press 🌐 key to” to “Do Nothing”, or Fn also opens the emoji picker."
                                : "Tap to start and stop. Hold to talk, release to stop. Esc cancels. Shift + the key pastes the last transcript again.",
                            noteColor: hotkey == HotkeyChoice.fn.rawValue ? .orange : .secondary, first: true) {
                    Picker("", selection: $hotkey) {
                        ForEach(HotkeyChoice.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                    .labelsHidden().fixedSize()
                }
                SettingsRow.toggle("Enter stops and pastes",
                                   note: "While recording, Return stops and pastes the transcript. Return does not reach the app you are typing in.",
                                   isOn: $enterStops)
                SettingsRow.toggle("Esc also cancels while transcribing",
                                   note: "Esc always cancels a recording. With this on, it also throws away a transcript that is still on its way.",
                                   isOn: $escDuringTranscribing)
                SettingsRow(title: "Stop automatically after") {
                    Picker("", selection: $maxMinutes) {
                        ForEach([1, 2, 4, 8], id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .labelsHidden().fixedSize()
                }
            }
            SettingsGroup(title: "Pasting") {
                SettingsRow.toggle("Paste into the active app",
                                   note: autoPaste ? "The transcript is typed where your cursor is." : "The transcript is only copied. Press ⌘V to paste.",
                                   first: true, isOn: $autoPaste)
                SettingsRow.toggle("Restore my clipboard after pasting",
                                   note: "OpenMic pastes through the clipboard. This puts back what you had copied before.",
                                   isOn: $restoreClipboard)
                    .disabled(!autoPaste).opacity(autoPaste ? 1 : 0.5)
                SettingsRow.toggle("Remove filler words",
                                   note: "Removes whole words “um”, “uh”, “erm” and “uhm”, then tidies adjacent commas and spaces.",
                                   isOn: $removeFillerWords)
            }
            SettingsGroup(title: "App") {
                SettingsRow.toggle("Play sounds", first: true, isOn: $sounds)
                SettingsRow(title: "Appearance") {
                    Picker("", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                    .labelsHidden().pickerStyle(.segmented).fixedSize()
                    .onChange(of: appearance) { Prefs.applyAppearance() }
                }
                SettingsRow(title: "Launch at login", note: loginError, noteColor: .orange) {
                    Toggle("", isOn: $launchAtLogin).labelsHidden().toggleStyle(BrandSwitch())
                        .onChange(of: launchAtLogin) { _, on in setLogin(on) }
                }
            }
        }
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

struct IndicatorsPane: View {
    @AppStorage(Key.showPill) private var showPill = true
    @AppStorage(Key.showStartingPill) private var showStartingPill = false
    @AppStorage(Key.pillPosition) private var pillPosition = "bottom"
    @AppStorage(Key.notchIsland) private var notchIsland = false
    @AppStorage(Key.pillWithIsland) private var pillWithIsland = false
    @AppStorage(Key.islandOnExternal) private var islandOnExternal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsGroup(title: "Floating pill") {
                SettingsRow.toggle("Show floating pill", first: true, isOn: $showPill)
                if showPill {
                    SettingsRow(title: "Position") {
                        Picker("", selection: $pillPosition) {
                            Text("Bottom center").tag("bottom")
                            Text("Bottom left").tag("bottomLeft")
                            Text("Bottom right").tag("bottomRight")
                            Text("Top center").tag("top")
                        }
                        .labelsHidden().fixedSize()
                    }
                    SettingsRow.toggle("Show \"Starting mic\" before recording",
                                       note: "Shows the pill while ChatGPT turns on the mic. Off: the pill appears once you can speak.",
                                       isOn: $showStartingPill)
                }
            }
            SettingsGroup(title: "Notch",
                          footer: notchIsland ? "Displays without the notch show the pill."
                                              : "Shows recording status around the MacBook notch instead of the pill.") {
                SettingsRow(title: "Show status in the notch", first: true) {
                    HStack(spacing: 12) {
                        Text("EXPERIMENTAL")
                            .font(.system(size: 9, weight: .bold)).tracking(0.6)
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.orange.opacity(0.15)))
                        Toggle("", isOn: $notchIsland).labelsHidden().toggleStyle(BrandSwitch())
                    }
                }
                if notchIsland {
                    SettingsRow.toggle("Also use a notch on external displays",
                                       note: "Adds a notch-style island at the top center of other displays.", isOn: $islandOnExternal)
                    SettingsRow.toggle("Also show the pill while recording",
                                       note: "Useful on big screens where the top edge is out of view.", isOn: $pillWithIsland)
                }
            }
        }
    }
}

struct DictionaryPane: View {
    @ObservedObject private var store = RuleStore.shared

    var body: some View {
        SettingsGroup(footer: "Fix words ChatGPT gets wrong: \"i phone\" → \"iPhone\". Add shortcuts for text you type often: \"my email\" → your address. Phrases match whole words, ignoring case, anywhere in a transcript. Say only the phrase to type just the replacement.") {
            HStack(spacing: 12) {
                Text("When I say").zoomed(width: 220).frame(alignment: .leading)
                Text("Type")
                Spacer()
            }
            .appFont(size: 12, weight: .semibold).foregroundStyle(.secondary)
            .padding(.horizontal, 16).padding(.vertical, 10)
            ForEach($store.rules) { $rule in
                Divider().padding(.horizontal, 14)
                HStack(alignment: .top, spacing: 12) {
                    TextField("When I say", text: $rule.from).labelsHidden().textFieldStyle(.roundedBorder).zoomed(width: 220)
                    Image(systemName: "arrow.right").foregroundStyle(.secondary).padding(.top, 4)
                    TextField("Type", text: $rule.to, axis: .vertical).labelsHidden().textFieldStyle(.roundedBorder).lineLimit(1...4)
                    Button {
                        store.rules.removeAll { $0.id == rule.id }
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless).padding(.top, 4).help("Remove")
                }
                .padding(.horizontal, 16).padding(.vertical, 8)
            }
            Divider().padding(.horizontal, 14)
            HStack {
                Button("Add phrase") { store.rules.append(Rule(from: "", to: "")) }
                Spacer()
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
    }
}

struct HistoryPane: View {
    @EnvironmentObject var store: Store
    @AppStorage(Key.retentionDays) private var retentionDays = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            SettingsGroup(footer: "To delete recent transcripts, use Clear above the history list.") {
                SettingsRow(title: "Keep transcripts", note: "Older transcripts are deleted automatically.", first: true) {
                    Picker("", selection: $retentionDays) {
                        Text("Forever").tag(0)
                        Text("1 day").tag(1)
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                    }
                    .labelsHidden().fixedSize()
                    .onChange(of: retentionDays) { _, days in store.purge(olderThanDays: days) }
                }
            }
            SettingsGroup {
                SettingsRow(title: "Saved transcripts", first: true) { Text("\(store.entries.count)").foregroundStyle(.secondary) }
                SettingsRow(title: "Words") { Text(store.totalWords.formatted()).foregroundStyle(.secondary) }
                SettingsRow(title: "History file", note: "Stored on this Mac with owner-only permissions.") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) }
                }
            }
        }
    }
}

/// Version, connection status, and the rarely used reset buttons.
struct AboutPane: View {
    @EnvironmentObject var ctl: Controller
    @State private var confirmRestore = false
    @State private var pinnedID = UserDefaults.standard.string(forKey: Bridge.pinKey)?
        .replacingOccurrences(of: "chrome-extension://", with: "") ?? "None"

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 14) {
                AppGlyph(size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("OpenMic").appFont(size: 17, weight: .semibold)
                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                        .appFont(size: 12).foregroundStyle(.secondary)
                }
            }
            SettingsGroup(title: "Connection") {
                SettingsRow(title: "Accessibility", first: true) {
                    if ctl.axTrusted {
                        Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Grant") { ctl.requestAccessibility() }
                    }
                }
                SettingsRow(title: "Chrome extension") {
                    Label(ctl.connected ? "Connected" : "Offline", systemImage: ctl.connected ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(ctl.connected ? .green : .secondary)
                }
                SettingsRow(title: "Trusted extension", note: "Reset after reinstalling the extension. The next extension to connect is trusted.") {
                    HStack {
                        Text(pinnedID).appFont(size: 12, design: .monospaced).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                        Button("Reset") {
                            UserDefaults.standard.removeObject(forKey: Bridge.pinKey)
                            pinnedID = "None"
                        }
                    }
                }
            }
            SettingsGroup {
                SettingsRow(title: "Restore default settings", note: "History, the dictionary and launch at login stay as they are.", first: true) {
                    Button("Restore…") { confirmRestore = true }
                }
            }
        }
        .confirmationDialog("Restore all settings to their defaults?", isPresented: $confirmRestore) {
            Button("Restore defaults", role: .destructive) { Prefs.restoreGeneralDefaults() }
        } message: {
            Text("History, the dictionary and launch at login stay as they are.")
        }
    }
}

/// Switch in the brand gradient. Draws the same in an inactive window and in README screenshots,
/// where the system switch turns gray.
struct BrandSwitch: ToggleStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(configuration.isOn ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.primary.opacity(0.15)))
                .frame(width: 40, height: 24)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 1)
                        .frame(width: 20, height: 20).padding(2)
                }
                .animation(.easeOut(duration: 0.15), value: configuration.isOn)
                .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}
