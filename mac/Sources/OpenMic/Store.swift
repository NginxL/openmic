import Foundation

struct Entry: Codable, Identifiable, Hashable {
    let id: UUID
    let date: Date
    let text: String
    let seconds: Double
    let app: String
    let bundleID: String?

    var words: Int { text.split(whereSeparator: { $0.isWhitespace }).count }
}

/// Transcript history, saved as JSON in Application Support.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var entries: [Entry] = []
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("openmic", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: url) {
            let dec = JSONDecoder()
            dec.dateDecodingStrategy = .iso8601
            entries = (try? dec.decode([Entry].self, from: data)) ?? []
        }
    }

    var fileURL: URL { url }

    func add(_ e: Entry) { entries.insert(e, at: 0); save() }
    /// The last single delete, kept until the undo toast closes or another delete replaces it.
    @Published private(set) var undoable: (entry: Entry, index: Int)?
    private var undoToken = UUID()
    static let undoSeconds: TimeInterval = 6

    func delete(_ e: Entry) {
        guard let i = entries.firstIndex(where: { $0.id == e.id }) else { return }
        entries.remove(at: i)
        save()
        undoable = (e, i)
        let token = UUID()
        undoToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + Store.undoSeconds) { [weak self] in
            guard let self, self.undoToken == token else { return }
            self.undoable = nil
        }
    }

    func undoDelete() {
        guard let (e, i) = undoable else { return }
        entries.insert(e, at: min(i, entries.count))
        undoable = nil
        save()
    }

    func dismissUndo() { undoable = nil }

    /// Transcripts dictated in the last `hours`. nil counts all of them.
    func count(withinHours hours: Int?) -> Int {
        guard let hours else { return entries.count }
        let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
        return entries.filter { $0.date >= cutoff }.count
    }

    /// Deletes transcripts from the last `hours`. nil deletes all of them.
    func clear(withinHours hours: Int? = nil) {
        if let hours {
            let cutoff = Date().addingTimeInterval(-Double(hours) * 3600)
            entries.removeAll { $0.date >= cutoff }
        } else {
            entries.removeAll()
        }
        undoable = nil
        save()
    }

    /// Deletes transcripts older than `days`. 0 keeps everything.
    func purge(olderThanDays days: Int) {
        guard days > 0 else { return }
        let cutoff = Date().addingTimeInterval(-Double(days) * 86400)
        let before = entries.count
        entries.removeAll { $0.date < cutoff }
        if entries.count != before { save() }
    }

    private func save() {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = .prettyPrinted
        try? enc.encode(entries).write(to: url, options: .atomic)
        // Transcripts can be private: owner read and write only.
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    // MARK: stats

    var totalWords: Int { entries.reduce(0) { $0 + $1.words } }
    var totalSeconds: Double { entries.reduce(0) { $0 + $1.seconds } }
    var todayWords: Int {
        entries.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.words }
    }
    var todayCount: Int { entries.filter { Calendar.current.isDateInToday($0.date) }.count }
    /// Speaking pace in words per minute.
    var wpm: Int { totalSeconds > 0 ? Int(Double(totalWords) / (totalSeconds / 60)) : 0 }
    /// Minutes saved compared with typing at 40 words per minute.
    var minutesSaved: Int { max(0, Int(Double(totalWords) / 40 - totalSeconds / 60)) }

    struct Day: Identifiable { let date: Date; let words: Int; var id: Date { date } }
    var last7Days: [Day] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().map { back in
            let d = cal.date(byAdding: .day, value: -back, to: today)!
            let w = entries.filter { cal.isDate($0.date, inSameDayAs: d) }.reduce(0) { $0 + $1.words }
            return Day(date: d, words: w)
        }
    }

    var topApps: [(app: String, count: Int)] {
        Dictionary(grouping: entries, by: \.app)
            .map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }
            .prefix(4)
            .map { (app: $0.0, count: $0.1) }
    }
}
