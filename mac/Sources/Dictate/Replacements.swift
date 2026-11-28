import Foundation

/// One find-and-replace rule applied to every transcript.
struct Rule: Codable, Identifiable, Hashable {
    var id = UUID()
    var from: String
    var to: String
    /// Match only whole words, so "AI" does not change "said".
    var wholeWord = true
    var caseSensitive = false
}

enum Replacements {
    /// Applies the rules in order. Empty `from` values are skipped.
    static func apply(_ rules: [Rule], to text: String) -> String {
        rules.reduce(text) { out, r in
            let find = r.from.trimmingCharacters(in: .whitespaces)
            guard !find.isEmpty else { return out }
            var pattern = NSRegularExpression.escapedPattern(for: find)
            if r.wholeWord { pattern = "(?<![\\p{L}\\p{N}_])" + pattern + "(?![\\p{L}\\p{N}_])" }
            let opts: NSRegularExpression.Options = r.caseSensitive ? [] : [.caseInsensitive]
            guard let re = try? NSRegularExpression(pattern: pattern, options: opts) else { return out }
            let range = NSRange(out.startIndex..., in: out)
            return re.stringByReplacingMatches(in: out, range: range,
                                               withTemplate: NSRegularExpression.escapedTemplate(for: r.to))
        }
    }
}

/// Dictionary rules, saved as JSON next to the history file.
@MainActor
final class RuleStore: ObservableObject {
    static let shared = RuleStore()

    @Published var rules: [Rule] = [] { didSet { save() } }
    private let url: URL

    init(url: URL? = nil) {
        if let url {
            self.url = url
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("chatgpt-dictate", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.url = dir.appendingPathComponent("dictionary.json")
        }
        if let data = try? Data(contentsOf: self.url) {
            rules = (try? JSONDecoder().decode([Rule].self, from: data)) ?? []
        }
    }

    func apply(to text: String) -> String { Replacements.apply(rules, to: text) }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        try? enc.encode(rules).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// Saved text pasted when the whole transcript equals the trigger, such as "my email".
struct Snippet: Codable, Identifiable, Hashable {
    var id = UUID()
    var trigger: String
    var text: String
}

enum Snippets {
    /// Lowercases and drops surrounding spaces and punctuation, so "My email." matches "my email".
    static func normalize(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
    }

    /// The snippet text if the whole transcript is a trigger, else nil.
    static func match(_ snippets: [Snippet], _ transcript: String) -> String? {
        let t = normalize(transcript)
        guard !t.isEmpty else { return nil }
        return snippets.first { normalize($0.trigger) == t }?.text
    }

    /// Replaces each trigger phrase with its text. Saying only a trigger pastes just the text,
    /// without the period ChatGPT adds. Inside a sentence, triggers match whole words, ignoring case.
    static func apply(_ snippets: [Snippet], to transcript: String) -> String {
        if let whole = match(snippets, transcript) { return whole }
        let rules = snippets.map { Rule(from: normalize($0.trigger), to: $0.text) }
        return Replacements.apply(rules, to: transcript)
    }
}

/// Snippets, saved as JSON next to the history file.
@MainActor
final class SnippetStore: ObservableObject {
    static let shared = SnippetStore()

    @Published var snippets: [Snippet] = [] { didSet { save() } }
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("chatgpt-dictate", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("snippets.json")
        if let data = try? Data(contentsOf: url) {
            snippets = (try? JSONDecoder().decode([Snippet].self, from: data)) ?? []
        }
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        try? enc.encode(snippets).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
