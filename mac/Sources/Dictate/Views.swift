import SwiftUI
import Charts

// MARK: - Menu bar panel

struct PanelView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ctl: Controller

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            VStack(spacing: 10) {
                if !ctl.axTrusted { PermissionBanner() }
                if let p = ctl.health?.problem { HealthBanner(message: p.message, fix: p.fix) }
                HeroCard()
                MetricsCard()
                WeekCard()
                RecentList()
            }
            .padding(12)
            Divider().opacity(0.5)
            footer
        }
        .frame(width: 360)
        .onAppear { ctl.checkHealth() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            AppGlyph(size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text("Dictate").font(.system(size: 14, weight: .semibold))
                HStack(spacing: 5) {
                    Circle().fill(ctl.connected ? Color.green : Color.secondary).frame(width: 6, height: 6)
                    Text(ctl.connected ? "Connected to ChatGPT" : "Chrome extension offline")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            IconButton(symbol: "arrow.uturn.backward", help: "Paste last transcript (Shift + dictation key)") { ctl.repasteLast() }
                .disabled(store.entries.isEmpty)
            IconButton(symbol: "clock.arrow.circlepath", help: "History") { openHistory() }
            SettingsLink {
                Image(systemName: "gearshape").font(.system(size: 13, weight: .medium))
                    .frame(width: 28, height: 28).contentShape(Circle())
            }
            .buttonStyle(.plain).foregroundStyle(.secondary).help("Settings")
            .simultaneousGesture(TapGesture().onEnded { NSApp.activate(ignoringOtherApps: true) })
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }

    private var footer: some View {
        HStack {
            Button { openHistory() } label: {
                Label("Open history", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.plain).foregroundStyle(.secondary).font(.callout)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary).font(.callout)
                .keyboardShortcut("q")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func openHistory() {
        HistoryWindow.shared.show()
    }
}

/// Shown when the extension reports a problem with the ChatGPT tab.
struct HealthBanner: View {
    @EnvironmentObject var ctl: Controller
    let message: String
    let fix: Health.Fix

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            VStack(spacing: 4) {
                Button(fix.rawValue) { ctl.apply(fix) }.controlSize(.small)
                Button("Check again") { ctl.checkHealth() }.controlSize(.small).buttonStyle(.plain)
                    .foregroundStyle(.secondary).font(.caption)
            }
        }
        .padding(10)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct PermissionBanner: View {
    @EnvironmentObject var ctl: Controller
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Accessibility access needed").font(.callout.weight(.semibold))
                Text("Required for the hotkey and pasting.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Grant") { ctl.requestAccessibility() }.controlSize(.small)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.12)))
    }
}

struct HeroCard: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var meter: AudioMeter
    @AppStorage(Key.hotkey) private var hotkeyRaw = HotkeyChoice.rightOption.rawValue
    private var hotkey: HotkeyChoice { HotkeyChoice(rawValue: hotkeyRaw) ?? .rightOption }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) { detail }
            Spacer(minLength: 8)
            RecordButton()
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 76)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isRecording ? AnyShapeStyle(Color.red.opacity(0.12)) : AnyShapeStyle(Brand.gradient.opacity(0.14)))
        )
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .animation(.easeInOut(duration: 0.2), value: ctl.state)
    }

    private var isRecording: Bool {
        if case .recording = ctl.state { return true }
        return false
    }

    @ViewBuilder private var detail: some View {
        switch ctl.state {
        case .idle where !ctl.connected:
            Text("Waiting for Chrome").font(.system(size: 15, weight: .semibold))
            Text("Open chatgpt.com in Chrome with the extension on.").font(.caption).foregroundStyle(.secondary)
        case .idle:
            Text("Ready to dictate").font(.system(size: 15, weight: .semibold))
            HStack(spacing: 4) {
                Text("Tap").foregroundStyle(.secondary)
                Keycap(text: hotkey.short)
                Text("or hold to talk").foregroundStyle(.secondary)
            }
            .font(.caption)
        case .starting:
            Text("Building connection").font(.system(size: 15, weight: .semibold))
            Text(ctl.openingTab ? "Opening ChatGPT, a few seconds" : "Speak after the chime")
                .font(.caption).foregroundStyle(.secondary)
        case .recording:
            HStack(spacing: 8) {
                PulsingDot()
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    Text(recordingLabel(ctx.date)).font(.system(size: 15, weight: .semibold).monospacedDigit())
                }
            }
            LiveBars(levels: meter.levels, height: 18, color: .red)
        case .transcribing:
            Text("Transcribing").font(.system(size: 15, weight: .semibold))
            ThinkingBars()
        case .failed(let msg):
            Text("Something went wrong").font(.system(size: 15, weight: .semibold))
            Text(msg).font(.caption).foregroundStyle(.orange).lineLimit(2)
        }
    }

    private func recordingLabel(_ now: Date) -> String {
        if case .recording(let since) = ctl.state { return "Listening  " + Format.clock(now.timeIntervalSince(since)) }
        return "Starting"
    }
}

struct RecordButton: View {
    @EnvironmentObject var ctl: Controller
    @State private var hover = false

    var body: some View {
        Button { ctl.toggle() } label: {
            ZStack {
                Circle().fill(active ? AnyShapeStyle(Color.red) : AnyShapeStyle(Brand.gradient))
                    .shadow(color: (active ? Color.red : Brand.violet).opacity(0.4), radius: hover ? 8 : 4, y: 2)
                Image(systemName: ctl.state == .transcribing ? "xmark" : active ? "stop.fill" : "mic.fill")
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)
            .scaleEffect(hover ? 1.05 : 1)
        }
        .buttonStyle(.plain)
        .help(ctl.state == .transcribing ? "Cancel" : "")
        .disabled(!ctl.connected && ctl.state != .transcribing)
        .opacity(ctl.connected ? 1 : 0.4)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
    }

    private var active: Bool {
        if case .recording = ctl.state { return true }
        return ctl.state == .starting
    }
}

struct MetricsCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Card {
            HStack(spacing: 0) {
                metric(Format.number(store.todayWords), "Words today")
                Divider().frame(height: 30)
                metric("\(store.todayCount)", "Dictations today")
                Divider().frame(height: 30)
                metric(Format.minutes(store.minutesSaved), "Time saved")
            }
        }
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 18, weight: .semibold, design: .rounded)).monospacedDigit()
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct WeekCard: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let days = store.last7Days
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("This week").font(.caption.weight(.semibold))
                    Spacer()
                    Text("\(Format.number(days.reduce(0) { $0 + $1.words })) words")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Chart(days) { d in
                    BarMark(x: .value("Day", d.date, unit: .day), y: .value("Words", max(d.words, 0)))
                        .cornerRadius(3)
                        .foregroundStyle(Calendar.current.isDateInToday(d.date)
                                         ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.primary.opacity(0.18)))
                }
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow)).font(.caption2)
                    }
                }
                .frame(height: 64)
            }
        }
    }
}

struct RecentList: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Recent").font(.caption.weight(.semibold))
                Spacer()
                Text("Click to copy").font(.caption2).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 4)
            if store.entries.isEmpty {
                Text("Your dictations will show up here.")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
            } else {
                ForEach(store.entries.prefix(3)) { RecentRow(entry: $0) }
            }
        }
    }
}

struct RecentRow: View {
    let entry: Entry
    @State private var hover = false
    @State private var copied = false

    var body: some View {
        Button { Clipboard.copy(entry.text); flashCopied() } label: {
            HStack(spacing: 8) {
                Image(nsImage: AppIcons.icon(for: entry.bundleID)).resizable().frame(width: 18, height: 18)
                Text(entry.text).lineLimit(1).font(.callout)
                Spacer(minLength: 6)
                if copied {
                    Label("Copied", systemImage: "checkmark").labelStyle(.titleAndIcon)
                        .font(.caption2).foregroundStyle(.green)
                } else {
                    Text(Format.ago(entry.date))
                        .font(.caption2).monospacedDigit().foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 6).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 7).fill(.primary.opacity(hover ? 0.07 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }

    private func flashCopied() {
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
    }
}

enum Clipboard {
    static func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }
}

// MARK: - History window

/// Main window: stats, this week, top apps and the full transcript history.
struct HistoryView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""

    private var filtered: [Entry] {
        query.isEmpty ? store.entries : store.entries.filter {
            $0.text.localizedCaseInsensitiveContains(query) || $0.app.localizedCaseInsensitiveContains(query)
        }
    }

    private var sections: [(title: String, entries: [Entry])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: filtered) { cal.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { day in
            let title = cal.isDateInToday(day) ? "Today"
                : cal.isDateInYesterday(day) ? "Yesterday"
                : day.formatted(.dateTime.weekday(.wide).month(.wide).day())
            return (title, groups[day]!)
        }
    }

    var body: some View {
        // ScrollView with a lazy stack, not List: expanding a long row re-lays out only that row.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                if query.isEmpty {
                    SummaryStrip().padding(.bottom, 28)
                }
                if filtered.isEmpty {
                    emptyState
                } else {
                    ForEach(sections, id: \.title) { section in
                        Section {
                            VStack(spacing: 10) {
                                ForEach(section.entries) { HistoryRow(entry: $0) }
                            }
                            .padding(.bottom, 24)
                        } header: {
                            HStack(alignment: .firstTextBaseline) {
                                Text(section.title).font(.system(size: 17, weight: .semibold))
                                Text("\(section.entries.count)").font(.system(size: 13)).foregroundStyle(.secondary)
                                Spacer()
                            }
                            .padding(.vertical, 10)
                            .background(.background)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .background(.background)
        .searchable(text: $query, placement: .toolbar, prompt: "Search transcripts")
        .toolbar {
            ToolbarItem {
                Button { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) } label: {
                    Label("Show in Finder", systemImage: "folder")
                }
                .help("Show history.json in Finder")
            }
            ToolbarItem {
                SettingsLink { Label("Settings", systemImage: "gearshape") }
                    .help("Settings")
                    .simultaneousGesture(TapGesture().onEnded { NSApp.activate(ignoringOtherApps: true) })
            }
        }
        .navigationTitle("Dictate")
        .frame(minWidth: 720, minHeight: 560)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            AppGlyph(size: 56).opacity(0.85)
            Text(query.isEmpty ? "No dictations yet" : "No matches").font(.title2.weight(.semibold))
            Text(query.isEmpty ? "Tap your dictation key anywhere to start." : "Try a different search.")
                .font(.system(size: 14)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }
}

/// Stat tiles, this week's chart and top apps.
struct SummaryStrip: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                stat("Dictations", Format.number(store.entries.count), "text.bubble.fill")
                stat("Words", Format.number(store.totalWords), "character.cursor.ibeam")
                stat("Pace", "\(store.wpm)", "speedometer", unit: "wpm")
                stat("Time saved", Format.minutes(store.minutesSaved), "hourglass")
            }
            HStack(alignment: .top, spacing: 14) {
                week.frame(maxWidth: .infinity)
                apps.frame(width: 260)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stat(_ label: String, _ value: String, _ symbol: String, unit: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Brand.gradient))
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                    if let unit { Text(unit).font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary) }
                }
                Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tile()
    }

    private var week: some View {
        let days = store.last7Days
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week").font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("\(Format.number(days.reduce(0) { $0 + $1.words })) words")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Chart(days) { d in
                BarMark(x: .value("Day", d.date, unit: .day), y: .value("Words", max(d.words, 0)))
                    .cornerRadius(5)
                    .foregroundStyle(Calendar.current.isDateInToday(d.date)
                                     ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.primary.opacity(0.18)))
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated)).font(.system(size: 11))
                }
            }
            .frame(minHeight: 110, maxHeight: .infinity)
        }
        .padding(18)
        .frame(maxHeight: .infinity, alignment: .top)
        .tile()
    }

    private var apps: some View {
        let top = store.topApps
        let total = max(1, top.reduce(0) { $0 + $1.count })
        return VStack(alignment: .leading, spacing: 12) {
            Text("Top apps").font(.system(size: 15, weight: .semibold))
            if top.isEmpty {
                Text("None yet").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            ForEach(top, id: \.app) { a in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(a.app).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        Spacer()
                        Text("\(a.count)").font(.system(size: 13)).foregroundStyle(.secondary).monospacedDigit()
                    }
                    GeometryReader { g in
                        Capsule().fill(.primary.opacity(0.08))
                            .overlay(alignment: .leading) {
                                Capsule().fill(Brand.gradient).frame(width: g.size.width * CGFloat(a.count) / CGFloat(total))
                            }
                    }
                    .frame(height: 5)
                }
            }
        }
        .padding(18)
        .frame(maxHeight: .infinity, alignment: .top)
        .tile()
    }
}

private extension View {
    func tile() -> some View {
        background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.06)))
    }
}

struct HistoryRow: View {
    @EnvironmentObject var store: Store
    let entry: Entry
    @State private var hover = false
    @State private var copied = false
    @State private var pasted = false
    @State private var expanded = false

    private var long: Bool { entry.text.count > 320 }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(nsImage: AppIcons.icon(for: entry.bundleID)).resizable().frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 10) {
                Text(entry.text)
                    .font(.system(size: 15)).lineSpacing(4).textSelection(.enabled)
                    .lineLimit(expanded ? nil : 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    Group {
                        Text(entry.app).fontWeight(.medium)
                        Text("·")
                        Text(entry.date, format: .dateTime.hour().minute())
                        Text("·")
                        Text("\(entry.words) words")
                        if entry.seconds > 0 {
                            Text("·")
                            Text(Format.clock(entry.seconds))
                        }
                    }
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    if long {
                        // No animation: the full text appears at once.
                        Button(expanded ? "Show less" : "Show more") { expanded.toggle() }
                            .buttonStyle(.plain).font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.violet)
                            .padding(.leading, 4)
                    }
                    Spacer(minLength: 8)
                    HStack(spacing: 6) {
                        RowAction(title: pasted ? "Pasted" : "Paste", symbol: pasted ? "checkmark" : "arrow.down.doc",
                                  help: Paster.lastExternalApp?.localizedName.map { "Paste into \($0)" } ?? "Paste") {
                            Paster.paste(entry.text, into: Paster.lastExternalApp, restore: Prefs.restoreClipboard)
                            flash($pasted)
                        }
                        .disabled(Paster.lastExternalApp == nil)
                        RowAction(title: copied ? "Copied" : "Copy", symbol: copied ? "checkmark" : "doc.on.doc", help: "Copy to clipboard") {
                            Clipboard.copy(entry.text)
                            flash($copied)
                        }
                        RowAction(title: "Delete", symbol: "trash", help: "Delete this transcript", destructive: true) {
                            store.delete(entry)
                        }
                    }
                    .opacity(hover || copied || pasted ? 1 : 0)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.primary.opacity(hover ? 0.07 : 0.04)))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
    }

    private func flash(_ flag: Binding<Bool>) {
        flag.wrappedValue = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { flag.wrappedValue = false }
    }
}

/// Labeled action button on a history row, so each action is clear without a tooltip.
struct RowAction: View {
    let title: String
    let symbol: String
    var help = ""
    var destructive = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(.primary.opacity(hover ? 0.14 : 0.08)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(destructive && hover ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary))
        .onHover { hover = $0 }
        .help(help)
    }
}
