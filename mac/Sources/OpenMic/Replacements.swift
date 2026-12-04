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
    /// Lowercases and drops surrounding spaces and punctuation, so "My email." matches "my email".
    static func normalize(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).lowercased()
    }

    /// Saying only a phrase pastes just its replacement, without the period ChatGPT adds.
    /// Otherwise each rule replaces its phrase wherever it appears, in order.
    static func apply(_ rules: [Rule], to text: String) -> String {
        let whole = normalize(text)
        if !whole.isEmpty, let r = rules.first(where: { normalize($0.from) == whole }) { return r.to }
        return rules.reduce(text) { out, r in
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

    /// Applies the optional filler-word pass after the user's dictionary rules.
    static func processTranscript(_ text: String, rules: [Rule], removeFillers: Bool) -> String {
        let processed = apply(rules, to: text)
        return removeFillers ? Replacements.removeFillers(from: processed) : processed
    }

    /// Removes only the fillers named in the issue, leaving words such as "umbrella" intact.
    static func removeFillers(from text: String) -> String {
        let rules = ["um", "uh", "erm", "uhm"].map { Rule(from: $0, to: "") }
        var out = apply(rules, to: text)
        out = replace(#"[ \t]+"#, in: out, with: " ")
        out = replace(#"[ \t]+([,.;:!?])"#, in: out, with: "$1")
        out = replace(#"(?:,[ \t]*){2,}"#, in: out, with: ", ")
        out = replace(#"^[ \t]*[,;:][ \t]*"#, in: out, with: "")
        out = replace(#",[ \t]*([.!?])"#, in: out, with: "$1")
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return re.stringByReplacingMatches(in: text, range: range, withTemplate: template)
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
                .appendingPathComponent("openmic", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.url = dir.appendingPathComponent("dictionary.json")
        }
        if let data = try? Data(contentsOf: self.url) {
            rules = (try? JSONDecoder().decode([Rule].self, from: data)) ?? []
        }
        migrateSnippets()
    }

    /// Snippets used to be a separate list. Move them into the rules once, then delete the old file.
    private func migrateSnippets() {
        struct Snippet: Decodable { var trigger: String; var text: String }
        let old = url.deletingLastPathComponent().appendingPathComponent("snippets.json")
        guard let data = try? Data(contentsOf: old),
              let snippets = try? JSONDecoder().decode([Snippet].self, from: data) else { return }
        rules += snippets.map { Rule(from: $0.trigger, to: $0.text) }
        try? FileManager.default.removeItem(at: old)
    }

    func apply(to text: String) -> String { Replacements.apply(rules, to: text) }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        try? enc.encode(rules).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

