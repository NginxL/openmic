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
            .appendingPathComponent("chatgpt-dictate", isDirectory: true)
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
    func delete(_ e: Entry) { entries.removeAll { $0.id == e.id }; save() }
    func clear() { entries.removeAll(); save() }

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
