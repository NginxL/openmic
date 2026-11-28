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
        VStack(spacing: 0) {
            SummaryStrip()
            Divider()
            if filtered.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(sections, id: \.title) { section in
                        Section {
                            ForEach(section.entries) { HistoryRow(entry: $0) }
                        } header: {
                            Text(section.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                        }
                        .listSectionSeparator(.hidden)
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
        }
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
        .navigationTitle("History")
        .frame(minWidth: 640, minHeight: 520)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            AppGlyph(size: 48).opacity(0.85)
            Text(query.isEmpty ? "No dictations yet" : "No matches").font(.title3.weight(.semibold))
            Text(query.isEmpty ? "Tap your dictation key anywhere to start." : "Try a different search.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SummaryStrip: View {
    @EnvironmentObject var store: Store

    var body: some View {
        HStack(spacing: 12) {
            stat("Dictations", Format.number(store.entries.count), "text.bubble")
            stat("Words", Format.number(store.totalWords), "character.cursor.ibeam")
            stat("Pace", "\(store.wpm) wpm", "speedometer")
            stat("Time saved", Format.minutes(store.minutesSaved), "hourglass")
        }
        .padding(16)
    }

    private func stat(_ label: String, _ value: String, _ symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Brand.gradient))
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.system(size: 16, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.primary.opacity(0.045)))
    }
}

struct HistoryRow: View {
    @EnvironmentObject var store: Store
    let entry: Entry
    private var pasteHelp: String {
        Paster.lastExternalApp?.localizedName.map { "Paste into \($0)" } ?? "Paste"
    }
    @State private var hover = false
    @State private var copied = false
    @State private var expanded = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(nsImage: AppIcons.icon(for: entry.bundleID)).resizable().frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.text).font(.system(size: 13)).lineSpacing(2).textSelection(.enabled)
                    .lineLimit(expanded ? nil : 4)
                if entry.text.count > 320 {
                    Button(expanded ? "Show less" : "Show more") { withAnimation(.easeOut(duration: 0.2)) { expanded.toggle() } }
                        .buttonStyle(.plain).font(.caption.weight(.medium)).foregroundStyle(Brand.violet)
                }
                HStack(spacing: 6) {
                    Text(entry.app)
                    Text("·")
                    Text(entry.date, format: .dateTime.hour().minute())
                    Text("·")
                    Text("\(entry.words) words")
                    if entry.seconds > 0 {
                        Text("·")
                        Text(Format.clock(entry.seconds))
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 2) {
                IconButton(symbol: "arrow.down.doc", help: pasteHelp) {
                    Paster.paste(entry.text, into: Paster.lastExternalApp, restore: Prefs.restoreClipboard)
                }
                .disabled(Paster.lastExternalApp == nil)
                IconButton(symbol: copied ? "checkmark" : "doc.on.doc", help: "Copy") {
                    Clipboard.copy(entry.text)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                IconButton(symbol: "trash", help: "Delete") { withAnimation { store.delete(entry) } }
            }
            .opacity(hover || copied ? 1 : 0)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
    }
}
