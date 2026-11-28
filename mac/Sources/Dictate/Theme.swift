import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Brand {
    static let violet = Color(red: 0.49, green: 0.36, blue: 1.00)
    static let blue = Color(red: 0.23, green: 0.51, blue: 0.96)
    static let gradient = LinearGradient(colors: [violet, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
}

enum Format {
    static func clock(_ s: TimeInterval) -> String {
        let t = max(0, Int(s))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
    static func minutes(_ m: Int) -> String {
        m < 60 ? "\(m)m" : "\(m / 60)h \(m % 60)m"
    }
    /// Short relative time: now, 9m, 2h, 3d.
    static func ago(_ d: Date) -> String {
        let s = Int(Date().timeIntervalSince(d))
        if s < 60 { return "now" }
        if s < 3600 { return "\(s / 60)m" }
        if s < 86400 { return "\(s / 3600)h" }
        return "\(s / 86400)d"
    }
    static func number(_ n: Int) -> String {
        n >= 10_000 ? String(format: "%.1fk", Double(n) / 1000) : n.formatted()
    }
}

/// App icon drawn in SwiftUI for headers.
struct AppGlyph: View {
    var size: CGFloat = 28
    private let heights: [CGFloat] = [0.3, 0.55, 0.85, 0.55, 0.3]

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(Brand.gradient)
            .frame(width: size, height: size)
            .overlay(
                HStack(spacing: size * 0.07) {
                    ForEach(heights.indices, id: \.self) { i in
                        Capsule().fill(.white).frame(width: size * 0.08, height: size * 0.6 * heights[i])
                    }
                }
            )
    }
}

/// Icon of the app a dictation went into.
enum AppIcons {
    private static var cache: [String: NSImage] = [:]
    static func icon(for bundleID: String?) -> NSImage {
        let key = bundleID ?? "?"
        if let img = cache[key] { return img }
        var img = NSWorkspace.shared.icon(for: .application)
        if let id = bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            img = NSWorkspace.shared.icon(forFile: url.path)
        }
        cache[key] = img
        return img
    }
}

struct Keycap: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 5).fill(.primary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.15)))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.07)))
    }
}

struct IconButton: View {
    let symbol: String
    var help: String = ""
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 28, height: 28)
                .background(Circle().fill(.primary.opacity(hover ? 0.1 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .onHover { hover = $0 }
        .help(help)
    }
}
