import SwiftUI
import Charts

struct PanelView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var ctl: Controller
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            StatusRow()
            if !ctl.axTrusted {
                Button("Grant Accessibility access (needed for hotkey and paste)") { ctl.requestAccessibility() }
                    .buttonStyle(.borderedProminent).tint(.orange)
            }
            StatsGrid()
            WeekChart()
            TopApps()
            Recent()
            Divider()
            HStack {
                Button("History") {
                    openWindow(id: "history")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Text("Tap Right ⌥ to toggle, hold to talk, Esc to cancel")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 380)
    }
}

struct StatusRow: View {
    @EnvironmentObject var ctl: Controller

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(label(now: ctx.date)).font(.headline)
            }
            Spacer()
            Button(isActive ? "Stop" : "Dictate") { ctl.toggle() }
                .disabled(ctl.state == .transcribing)
        }
    }

    private var isActive: Bool {
        if case .recording = ctl.state { return true }
        return ctl.state == .starting
    }

    private var color: Color {
        switch ctl.state {
        case .idle: return ctl.connected ? .green : .gray
        case .starting, .recording: return .red
        case .transcribing: return .blue
        case .failed: return .orange
        }
    }

    private func label(now: Date) -> String {
        switch ctl.state {
        case .idle: return ctl.connected ? "Ready" : "Waiting for Chrome extension"
        case .starting: return "Starting…"
        case .recording(let since):
            let s = Int(now.timeIntervalSince(since))
            return String(format: "Recording %d:%02d", s / 60, s % 60)
        case .transcribing: return "Transcribing…"
        case .failed(let msg): return msg
        }
    }
}

struct StatsGrid: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                Tile(value: "\(store.todayWords)", label: "Words today")
                Tile(value: "\(store.totalWords)", label: "Words total")
            }
            GridRow {
                Tile(value: "\(store.entries.count)", label: "Dictations")
                Tile(value: "\(store.minutesSaved) min", label: "Saved vs typing at 40 wpm")
            }
        }
    }
}

struct Tile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.weight(.semibold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct WeekChart: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Words, last 7 days").font(.caption).foregroundStyle(.secondary)
            Chart(store.last7Days) { d in
                BarMark(x: .value("Day", d.date, unit: .day), y: .value("Words", d.words))
                    .foregroundStyle(.tint)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
            .frame(height: 80)
        }
    }
}

struct TopApps: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if !store.topApps.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Top apps").font(.caption).foregroundStyle(.secondary)
                ForEach(store.topApps, id: \.app) { a in
                    HStack {
                        Text(a.app)
                        Spacer()
                        Text("\(a.count)").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .font(.callout)
                }
            }
        }
    }
}

struct Recent: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if !store.entries.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Recent (click to copy)").font(.caption).foregroundStyle(.secondary)
                ForEach(store.entries.prefix(4)) { EntryRow(entry: $0, lines: 2) }
            }
        }
    }
}

struct EntryRow: View {
    let entry: Entry
    let lines: Int
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(entry.text, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { copied = false }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.text).lineLimit(lines).multilineTextAlignment(.leading)
                Text(copied ? "Copied" : "\(entry.app) · \(entry.words) words · \(entry.date.formatted(.relative(presentation: .named)))")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""

    private var filtered: [Entry] {
        query.isEmpty ? store.entries : store.entries.filter {
            $0.text.localizedCaseInsensitiveContains(query) || $0.app.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List(filtered) { e in
            EntryRow(entry: e, lines: 6)
                .contextMenu { Button("Delete", role: .destructive) { store.delete(e) } }
        }
        .searchable(text: $query)
        .overlay { if store.entries.isEmpty { Text("No dictations yet").foregroundStyle(.secondary) } }
        .toolbar {
            Button("Show file") { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) }
        }
        .frame(minWidth: 480, minHeight: 400)
    }
}
