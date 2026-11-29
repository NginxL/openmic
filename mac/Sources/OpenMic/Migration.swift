import Foundation

/// One-time move of settings and history from the pre-rename app (chatgpt-dictate).
/// Runs before Store loads. Safe to call on every launch.
enum Migration {
    static let oldDomain = "local.chatgpt-dictate"
    static let doneKey = "migratedFromChatGPTDictate"

    static func run() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: doneKey) else { return }

        // Preferences. The extension pin is dropped: the extension re-pins on its next connect.
        if let old = d.persistentDomain(forName: oldDomain) {
            for (k, v) in old where k != Bridge.pinKey && d.object(forKey: k) == nil {
                d.set(v, forKey: k)
            }
        }

        // History and dictionary.
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let oldDir = support.appendingPathComponent("chatgpt-dictate", isDirectory: true)
        let newDir = support.appendingPathComponent("openmic", isDirectory: true)
        if fm.fileExists(atPath: oldDir.path), !fm.fileExists(atPath: newDir.path) {
            do { try fm.moveItem(at: oldDir, to: newDir) } catch { NSLog("[openmic] migration: \(error)") }
        }

        d.set(true, forKey: doneKey)
    }
}
