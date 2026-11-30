import AppKit
import SwiftUI

/// The notch rect of a screen, in screen coordinates. nil on screens without a notch.
enum NotchGeometry {
    static func rect(of screen: NSScreen) -> NSRect? {
        let h = screen.safeAreaInsets.top
        guard h > 0, let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea else { return nil }
        let f = screen.frame
        let w = f.width - l.width - r.width
        guard w > 0 else { return nil }
        return NSRect(x: f.minX + l.width, y: f.maxY - h, width: w, height: h)
    }

    static var notchScreen: NSScreen? { NSScreen.screens.first { rect(of: $0) != nil } }
}

/// Shared by the window and the view: notch size, hover and the size the island is drawn at.
@MainActor
final class IslandModel: ObservableObject {
    @Published var notch = CGSize(width: 200, height: 32)
    @Published var hovering = false
}

/// A borderless panel over the notch. It ignores the mouse until the cursor enters the island,
/// so menu bar items next to the notch keep working. It never takes focus, so Stop still pastes
/// into the app in front.
@MainActor
final class NotchWindow {
    static let panelSize = NSSize(width: 640, height: 220)
    static let ear: CGFloat = 34
    static let hoverSize = CGSize(width: 400, height: 58)

    private let panel: NSPanel
    private let model = IslandModel()
    private unowned let ctl: Controller
    private var notchRect: NSRect?
    private var monitors: [Any] = []
    private var collapse: DispatchWorkItem?

    init(controller: Controller) {
        ctl = controller
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: Self.panelSize),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.ignoresMouseEvents = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let root = NotchIsland()
            .environmentObject(controller).environmentObject(controller.meter)
            .environmentObject(controller.store).environmentObject(model)
        panel.contentView = FirstClickHostingView(rootView: root)
        place()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.place() }
        }
        let onMove: (NSEvent) -> Void = { [weak self] _ in Task { @MainActor in self?.track() } }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved], handler: onMove) { monitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved], handler: { onMove($0); return $0 }) {
            monitors.append(l)
        }
    }

    /// True when the island is available on this Mac and turned on.
    var available: Bool { notchRect != nil && Prefs.notchIsland }

    func place() {
        guard let screen = NotchGeometry.notchScreen, let r = NotchGeometry.rect(of: screen) else {
            notchRect = nil; panel.orderOut(nil); return
        }
        notchRect = r
        model.notch = r.size
        let s = Self.panelSize
        panel.setFrame(NSRect(x: r.midX - s.width / 2, y: screen.frame.maxY - s.height, width: s.width, height: s.height),
                       display: true)
        if Prefs.notchIsland { panel.orderFrontRegardless() } else { panel.orderOut(nil) }
    }

    /// Hover area in screen coordinates: the notch at rest, the open island while hovering.
    private func hoverRect() -> NSRect? {
        guard let r = notchRect else { return nil }
        if model.hovering {
            let w = max(Self.hoverSize.width, r.width + 2 * Self.ear)
            let h = r.height + Self.hoverSize.height
            return NSRect(x: r.midX - w / 2, y: r.maxY - h, width: w, height: h).insetBy(dx: -8, dy: -8)
        }
        return r.insetBy(dx: -6, dy: 0)
    }

    private func track() {
        guard available, let rect = hoverRect() else { return }
        let inside = NSMouseInRect(NSEvent.mouseLocation, rect, false)
        if inside {
            collapse?.cancel(); collapse = nil
            if !model.hovering { model.hovering = true; panel.ignoresMouseEvents = false }
        } else if model.hovering, collapse == nil {
            // A short delay stops flicker when the cursor grazes the edge.
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.collapse = nil
                self.model.hovering = false
                self.panel.ignoresMouseEvents = true
            }
            collapse = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        }
    }
}

/// Buttons react to the first click without activating OpenMic.
final class FirstClickHostingView<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Shape

/// The notch silhouette: flared top shoulders that melt into the menu bar, rounded bottom corners.
struct IslandShape: Shape {
    var bottomRadius: CGFloat
    var shoulder: CGFloat = 6

    var animatableData: CGFloat {
        get { bottomRadius }
        set { bottomRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let s = shoulder
        let r = min(bottomRadius, (rect.width - 2 * s) / 2, rect.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + s, y: rect.minY + s), control: CGPoint(x: rect.minX + s, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + s, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + s + r, y: rect.maxY), control: CGPoint(x: rect.minX + s, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - s - r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - s, y: rect.maxY - r), control: CGPoint(x: rect.maxX - s, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - s, y: rect.minY + s))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - s, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: - View

struct NotchIsland: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: IslandModel

    private static let spring = Animation.spring(response: 0.4, dampingFraction: 0.8)

    /// What the island shows beside the notch when nobody hovers.
    private enum Ears: Equatable { case none, opening, recording, transcribing, done, error }

    private var ears: Ears {
        switch ctl.state {
        case .starting: return ctl.openingTab ? .opening : .none
        case .recording: return .recording
        case .transcribing: return .transcribing
        case .idle, .failed:
            switch ctl.pillPhase {
            case .pasted, .copied: return .done
            case .error: return .error
            default: return .none
            }
        }
    }

    private var hovering: Bool { model.hovering }
    private var atRest: Bool { !hovering && ears == .none }
    private var shoulder: CGFloat { 6 }

    private var size: CGSize {
        let n = model.notch
        let base = n.width + 2 * shoulder
        if hovering {
            return CGSize(width: max(NotchWindow.hoverSize.width, base + 2 * NotchWindow.ear),
                          height: n.height + NotchWindow.hoverSize.height)
        }
        if ears != .none { return CGSize(width: base + 2 * NotchWindow.ear, height: n.height) }
        return CGSize(width: base, height: n.height)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // At rest nothing is drawn: the island only listens for hover over the notch.
                IslandShape(bottomRadius: hovering ? 22 : 10, shoulder: shoulder)
                    .fill(Color.black)
                    .opacity(atRest ? 0 : 1)
                    .shadow(color: .black.opacity(hovering ? 0.45 : 0), radius: 18, y: 8)

                VStack(spacing: 0) {
                    earRow.frame(height: model.notch.height)
                    if hovering {
                        HoverPanel()
                            .padding(.horizontal, 18 + shoulder)
                            .frame(maxHeight: .infinity)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top))
                                    .animation(Self.spring.delay(0.08)),
                                removal: .opacity.animation(.easeOut(duration: 0.1))))
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .animation(Self.spring, value: size)
            .animation(Self.spring, value: ears)
            .animation(.easeOut(duration: 0.25), value: atRest)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }

    /// Left and right of the notch. The middle stays empty: nothing can draw in the cutout.
    private var earRow: some View {
        HStack(spacing: 0) {
            ZStack { leftEar }.frame(width: NotchWindow.ear)
            Spacer(minLength: model.notch.width)
            ZStack { rightEar }.frame(width: NotchWindow.ear)
        }
        .padding(.horizontal, shoulder)
        .opacity(ears == .none && !hovering ? 0 : 1)
    }

    @ViewBuilder private var leftEar: some View {
        switch ears {
        case .recording: GlowDot(color: .red).transition(.opacity.combined(with: .scale(scale: 0.4)))
        case .opening: GlowDot(color: .white.opacity(0.6)).transition(.opacity)
        case .error: GlowDot(color: .orange, pulsing: false).transition(.opacity)
        case .transcribing, .done, .none: EmptyView()
        }
    }

    @ViewBuilder private var rightEar: some View {
        switch ears {
        case .recording: MiniBars().transition(.opacity)
        case .transcribing: MiniWave().transition(.opacity)
        case .done:
            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                .foregroundStyle(.green).transition(.opacity.combined(with: .scale(scale: 0.5)))
        case .opening, .error, .none: EmptyView()
        }
    }
}

/// The detail panel under the notch while the mouse is over the island.
private struct HoverPanel: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var store: Store
    @EnvironmentObject var meter: AudioMeter

    var body: some View {
        HStack(spacing: 12) {
            status
            Spacer(minLength: 8)
            actions
        }
        .font(.system(size: 13, weight: .medium, design: .rounded))
        .foregroundStyle(.white.opacity(0.85))
    }

    @ViewBuilder private var status: some View {
        switch ctl.state {
        case .recording(let since):
            GlowDot(color: .red)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(Format.clock(ctx.date.timeIntervalSince(since))).monospacedDigit()
            }
            LiveBars(levels: Array(meter.levels.suffix(12)), height: 20)
        case .transcribing:
            ThinkingBars()
            Text("Transcribing")
        case .starting:
            GlowDot(color: .white.opacity(0.6))
            Text(ctl.openingTab ? "Opening ChatGPT" : "Starting mic")
        case .failed(let msg):
            GlowDot(color: .orange, pulsing: false)
            Text(msg).lineLimit(1).truncationMode(.tail)
        case .idle:
            if !ctl.connected {
                GlowDot(color: .gray, pulsing: false)
                Text("Chrome extension offline").foregroundStyle(.white.opacity(0.6))
            } else if let p = ctl.health?.problem {
                GlowDot(color: .orange, pulsing: false)
                Text(p.message).lineLimit(1).truncationMode(.tail)
            } else if let last = store.entries.first?.text {
                Text(last).lineLimit(1).truncationMode(.tail).foregroundStyle(.white.opacity(0.7))
            } else {
                GlowDot(color: .green, pulsing: false)
                Text("Ready")
            }
        }
    }

    @ViewBuilder private var actions: some View {
        switch ctl.state {
        case .recording, .starting:
            IslandButton(symbol: "xmark", help: "Discard") { ctl.cancel(force: true) }
            IslandButton(symbol: "stop.fill", help: "Stop and paste", prominent: true) { ctl.stop() }
        case .transcribing:
            IslandButton(symbol: "xmark", help: "Discard") { ctl.cancel(force: true) }
        case .idle, .failed:
            if ctl.connected, let p = ctl.health?.problem {
                IslandButton(symbol: "wrench.and.screwdriver", help: p.fix.rawValue) { ctl.apply(p.fix) }
            }
            if store.entries.first != nil {
                IslandButton(symbol: "arrow.uturn.backward", help: "Paste last again") { ctl.repasteLast() }
            }
            IslandButton(symbol: "clock.arrow.circlepath", help: "History") { HistoryWindow.shared.show() }
            IslandButton(symbol: "mic.fill", help: "Start dictation", prominent: true) { ctl.toggle() }
                .disabled(!ctl.connected)
                .opacity(ctl.connected ? 1 : 0.35)
        }
    }
}

private struct IslandButton: View {
    let symbol: String
    let help: String
    var prominent = false
    let action: () -> Void
    @State private var over = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 30, height: 30)
                .foregroundStyle(prominent ? Color.black : .white.opacity(0.9))
                .background(Circle().fill(prominent ? Color.white.opacity(over ? 1 : 0.9)
                                                    : Color.white.opacity(over ? 0.2 : 0.1)))
                .scaleEffect(over ? 1.06 : 1)
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { over = h } }
    }
}

/// A small dot with a soft, breathing glow.
struct GlowDot: View {
    var color: Color
    var pulsing = true
    @State private var on = false

    var body: some View {
        Circle().fill(color).frame(width: 7, height: 7)
            .shadow(color: color.opacity(on ? 0.9 : 0.3), radius: on ? 5 : 2)
            .opacity(pulsing ? (on ? 1 : 0.55) : 1)
            .onAppear {
                guard pulsing else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { on = true }
            }
    }
}

/// Five bars from the live mic level, small enough for the ear of the notch.
private struct MiniBars: View {
    @EnvironmentObject var meter: AudioMeter
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(meter.levels.suffix(5).enumerated()), id: \.offset) { _, v in
                Capsule().fill(Color.white.opacity(0.9)).frame(width: 2.5, height: 3 + 11 * min(1, sqrt(v) * 1.2))
            }
        }
        .frame(height: 14)
        .animation(.easeOut(duration: 0.12), value: meter.levels)
    }
}

/// A small traveling wave while ChatGPT transcribes.
private struct MiniWave: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(Brand.gradient)
                        .frame(width: 2.5, height: 4 + 9 * (0.5 + 0.5 * sin(t * 6 - Double(i) * 0.8)))
                }
            }
            .frame(height: 14)
        }
    }
}
