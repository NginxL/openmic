import SwiftUI

/// Main-window zoom, like a browser's: ⌘+ and ⌘− in 10% steps, ⌘0 back to 100%.
/// Views read it through `appFont` and `zoomed`, so text stays sharp and the layout reflows.
/// The menu bar panel, the pill and the notch do not set it and stay at 100%.
@MainActor
final class Zoom: ObservableObject {
    static let shared = Zoom()
    static let levels: [Double] = [0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5]

    @Published private(set) var level: Double
    /// True for a moment after a change, to show the percentage toast.
    @Published private(set) var showToast = false
    private var toastToken = UUID()

    private init() {
        let saved = UserDefaults.standard.double(forKey: Key.zoom)
        level = Zoom.levels.contains(saved) ? saved : 1.0
    }

    var percent: Int { Int((level * 100).rounded()) }
    var canZoomIn: Bool { level < Zoom.levels.last! }
    var canZoomOut: Bool { level > Zoom.levels.first! }

    func zoomIn() { step(1) }
    func zoomOut() { step(-1) }
    func reset() { set(1.0) }

    private func step(_ by: Int) {
        let i = Zoom.levels.firstIndex(of: level) ?? 2
        set(Zoom.levels[max(0, min(Zoom.levels.count - 1, i + by))])
    }

    private func set(_ new: Double) {
        level = new
        UserDefaults.standard.set(new, forKey: Key.zoom)
        showToast = true
        let token = UUID()
        toastToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.toastToken == token else { return }
            self.showToast = false
        }
    }
}

private struct ZoomKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }

extension EnvironmentValues {
    var zoom: CGFloat {
        get { self[ZoomKey.self] }
        set { self[ZoomKey.self] = newValue }
    }
}

private struct AppFont: ViewModifier {
    @Environment(\.zoom) private var zoom
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let digits: Bool

    func body(content: Content) -> some View {
        let f = Font.system(size: size * zoom, weight: weight, design: design)
        content.font(digits ? f.monospacedDigit() : f)
    }
}

private struct Zoomed: ViewModifier {
    @Environment(\.zoom) private var zoom
    let width: CGFloat?
    let height: CGFloat?

    func body(content: Content) -> some View {
        content.frame(width: width.map { $0 * zoom }, height: height.map { $0 * zoom })
    }
}

extension View {
    /// A system font scaled by the window zoom.
    func appFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default,
                 digits: Bool = false) -> some View {
        modifier(AppFont(size: size, weight: weight, design: design, digits: digits))
    }

    /// A fixed frame scaled by the window zoom, for icons and sidebars.
    func zoomed(width: CGFloat? = nil, height: CGFloat? = nil) -> some View {
        modifier(Zoomed(width: width, height: height))
    }
}

/// Shows the zoom level for a moment after it changes. Reset goes back to 100%.
struct ZoomToast: View {
    @ObservedObject private var zoom = Zoom.shared

    var body: some View {
        if zoom.showToast {
            HStack(spacing: 12) {
                Image(systemName: "plus.magnifyingglass").foregroundStyle(.secondary)
                Text("\(zoom.percent)%").font(.system(size: 13, weight: .semibold).monospacedDigit())
                if zoom.level != 1 {
                    Button("Reset") { zoom.reset() }
                        .buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundStyle(Brand.violet)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.primary.opacity(0.1)))
            .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
            .transition(.opacity)
        }
    }
}

/// View menu items with the browser shortcuts.
struct ZoomCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Button("Zoom In") { Zoom.shared.zoomIn() }.keyboardShortcut("=")
            Button("Zoom Out") { Zoom.shared.zoomOut() }.keyboardShortcut("-")
            Button("Actual Size") { Zoom.shared.reset() }.keyboardShortcut("0")
        }
    }
}
