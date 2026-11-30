import AppKit
import SwiftUI

/// Where the island sits on a screen, in screen coordinates.
enum NotchGeometry {
    /// The hardware notch. nil on screens without one.
    static func rect(of screen: NSScreen) -> NSRect? {
        let h = screen.safeAreaInsets.top
        guard h > 0, let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea else { return nil }
        let f = screen.frame
        let w = f.width - l.width - r.width
        guard w > 0 else { return nil }
        return NSRect(x: f.minX + l.width, y: f.maxY - h, width: w, height: h)
    }

    /// The hardware notch, or a virtual one at the top center of screens without a notch,
    /// as tall as the menu bar.
    static func island(of screen: NSScreen) -> NSRect {
        if let r = rect(of: screen) { return r }
        let f = screen.frame
        let bar = f.maxY - screen.visibleFrame.maxY
        let h = bar > 10 ? bar : 24
        let w: CGFloat = 180
        return NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h)
    }

    static func screenUnderMouse() -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
    }
}

/// Shared by the window and the view.
@MainActor
final class IslandModel: ObservableObject {
    @Published var notch = CGSize(width: 200, height: 32)
    @Published var hovering = false
}

// MARK: - Layout

/// Every island size in one place, so the window's hover area and the drawing always agree.
enum IslandLayout {
    static let shoulder: CGFloat = 6
    static let ear: CGFloat = 34
    static let bulge: CGFloat = 5
    static let hoverWidth: CGFloat = 400
    static let previewWidth: CGFloat = 330
    static let row: CGFloat = 28
    static let controls: CGFloat = 52

    /// What shows beside the notch when nobody hovers.
    enum Ears: Equatable { case none, pressed, opening, recording, transcribing, done, error }

    @MainActor static func ears(_ ctl: Controller) -> Ears {
        switch ctl.state {
        case .starting: return ctl.openingTab ? .opening : .pressed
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

    /// History rows on the idle hover panel.
    @MainActor static func historyRows(_ ctl: Controller) -> Int {
        switch ctl.state {
        case .idle, .failed: return ctl.connected ? min(3, ctl.store.entries.count) : 0
        default: return 0
        }
    }

    @MainActor static func size(_ ctl: Controller, notch n: CGSize, hovering: Bool) -> CGSize {
        let base = n.width + 2 * shoulder
        if hovering {
            let rows = CGFloat(historyRows(ctl))
            let list = rows > 0 ? rows * row + 10 : 0
            return CGSize(width: max(hoverWidth, base + 2 * ear), height: n.height + list + controls)
        }
        switch ears(ctl) {
        case .none: return CGSize(width: base, height: n.height)
        case .pressed: return CGSize(width: base + 2 * bulge, height: n.height + bulge)
        case .done: return CGSize(width: max(previewWidth, base + 2 * ear), height: n.height + 30)
        default: return CGSize(width: base + 2 * ear, height: n.height)
        }
    }
}

// MARK: - Window

/// A borderless panel over the notch. It ignores the mouse until the cursor enters the island,
/// so menu bar items keep working. It never takes focus, so Stop still pastes into the app in front.
/// On a screen without a notch it sits over a virtual notch at the top center.
@MainActor
final class NotchWindow {
    static let panelSize = NSSize(width: 640, height: 260)

    private let panel: NSPanel
    private let model = IslandModel()
    private unowned let ctl: Controller
    private var notchRect: NSRect?
    private var screen: NSScreen?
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

    /// Moves the island to the screen under the mouse. Called when dictation starts.
    func follow() {
        let s = NotchGeometry.screenUnderMouse()
        if s != screen { place(on: s) }
    }

    func place(on target: NSScreen? = nil) {
        guard Prefs.notchIsland, let s = target ?? screen ?? NotchGeometry.screenUnderMouse() else {
            panel.orderOut(nil); return
        }
        screen = s
        let r = NotchGeometry.island(of: s)
        notchRect = r
        if model.notch != r.size { model.notch = r.size }
        let size = Self.panelSize
        panel.setFrame(NSRect(x: r.midX - size.width / 2, y: s.frame.maxY - size.height,
                              width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
    }

    /// Hover area in screen coordinates: the notch at rest, the open island while hovering.
    private func hoverRect() -> NSRect? {
        guard let r = notchRect else { return nil }
        if model.hovering {
            let s = IslandLayout.size(ctl, notch: r.size, hovering: true)
            return NSRect(x: r.midX - s.width / 2, y: r.maxY - s.height, width: s.width, height: s.height)
                .insetBy(dx: -8, dy: -8)
        }
        return r.insetBy(dx: -6, dy: 0)
    }

    private func track() {
        guard Prefs.notchIsland else { return }
        let mouse = NSEvent.mouseLocation
        // An idle island follows the mouse to another screen, so hover works there too.
        if !model.hovering, IslandLayout.ears(ctl) == .none,
           let s = NotchGeometry.screenUnderMouse(), s != screen {
            place(on: s)
        }
        guard let r = notchRect, let rect = hoverRect() else { return }
        // Heading for a menu bar item beside the notch: close at once so the click goes through.
        let inMenuBar = mouse.y >= r.minY && (mouse.x < r.minX - 6 || mouse.x > r.maxX + 6)
        if model.hovering, inMenuBar {
            collapse?.cancel(); collapse = nil
            setHover(false)
            return
        }
        if NSMouseInRect(mouse, rect, false) {
            collapse?.cancel(); collapse = nil
            if !model.hovering { setHover(true) }
        } else if model.hovering, collapse == nil {
            // A short delay stops flicker when the cursor grazes the edge.
            let work = DispatchWorkItem { [weak self] in
                self?.collapse = nil
                self?.setHover(false)
            }
            collapse = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        }
    }

    private func setHover(_ on: Bool) {
        model.hovering = on
        panel.ignoresMouseEvents = !on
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
    var shoulder: CGFloat = IslandLayout.shoulder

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
    @EnvironmentObject var meter: AudioMeter
    @EnvironmentObject var model: IslandModel
    @Namespace private var ns

    private static let spring = Animation.spring(response: 0.4, dampingFraction: 0.8)

    private var ears: IslandLayout.Ears { IslandLayout.ears(ctl) }
    private var hovering: Bool { model.hovering }
    private var atRest: Bool { !hovering && ears == .none }
    private var size: CGSize { IslandLayout.size(ctl, notch: model.notch, hovering: hovering) }

    /// Mic level for the glow: the loudest of the last few samples, 0...1.
    private var level: CGFloat {
        guard ears == .recording else { return 0 }
        return min(1, sqrt(meter.levels.suffix(3).max() ?? 0) * 1.2)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                IslandShape(bottomRadius: hovering ? 22 : (ears == .done ? 16 : 10))
                    .fill(Color.black)
                    // The mic glow: a red halo that brightens with the voice.
                    .shadow(color: .red.opacity(hovering ? 0 : 0.15 + 0.6 * level), radius: 4 + 10 * level, y: 2)
                    .shadow(color: .black.opacity(hovering ? 0.45 : 0), radius: 18, y: 8)
                    .overlay(alignment: .bottom) { glowLine }
                    .opacity(atRest ? 0 : 1)

                VStack(spacing: 0) {
                    earRow.frame(height: model.notch.height)
                    if hovering {
                        HoverPanel()
                            .padding(.horizontal, 18 + IslandLayout.shoulder)
                            .frame(maxHeight: .infinity)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top))
                                    .animation(Self.spring.delay(0.08)),
                                removal: .opacity.animation(.easeOut(duration: 0.1))))
                    } else if ears == .done {
                        preview.transition(.opacity.animation(.easeOut(duration: 0.2).delay(0.08)))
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

    /// A thin red line along the bottom edge whose width follows the voice.
    private var glowLine: some View {
        Capsule()
            .fill(LinearGradient(colors: [.red.opacity(0), .red, .red.opacity(0)], startPoint: .leading, endPoint: .trailing))
            .frame(width: max(0, (size.width - 40) * (0.25 + 0.75 * level)), height: 1.5)
            .opacity(ears == .recording && !hovering ? 0.4 + 0.6 * level : 0)
            .padding(.bottom, 1)
            .animation(.easeOut(duration: 0.12), value: level)
    }

    /// The notch row. The middle stays empty: nothing can draw in the cutout.
    private var earRow: some View {
        HStack(spacing: 0) {
            ZStack { indicator }.frame(width: IslandLayout.ear)
            Spacer(minLength: 0)
            ZStack { rightEar }.frame(width: IslandLayout.ear)
        }
        .padding(.horizontal, IslandLayout.shoulder)
        .opacity(ears == .none || ears == .pressed ? 0 : 1)
    }

    /// One indicator that morphs: red dot while recording, wave while transcribing, check when done.
    @ViewBuilder private var indicator: some View {
        switch ears {
        case .recording:
            GlowDot(color: .red).matchedGeometryEffect(id: "indicator", in: ns)
        case .transcribing:
            MiniWave().matchedGeometryEffect(id: "indicator", in: ns)
        case .done:
            Image(systemName: ctl.pillPhase == .copied ? "doc.on.clipboard.fill" : "checkmark")
                .font(.system(size: 11, weight: .bold)).foregroundStyle(.green)
                .matchedGeometryEffect(id: "indicator", in: ns)
        case .opening: GlowDot(color: .white.opacity(0.6))
        case .error: GlowDot(color: .orange, pulsing: false)
        case .none, .pressed: EmptyView()
        }
    }

    /// The app the transcript goes to.
    @ViewBuilder private var rightEar: some View {
        switch ears {
        case .recording, .transcribing:
            if let icon = ctl.targetApp?.icon {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: 16, height: 16)
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        default: EmptyView()
        }
    }

    /// The first words of what was just pasted.
    private var preview: some View {
        let words = (store.entries.first?.text ?? "").split(separator: " ")
        let line = words.prefix(6).joined(separator: " ") + (words.count > 6 ? "…" : "")
        return Text(line)
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.8))
            .lineLimit(1).truncationMode(.tail)
            .padding(.horizontal, 22)
            .frame(height: 26)
    }
}

/// The detail panel under the notch while the mouse is over the island.
private struct HoverPanel: View {
    @EnvironmentObject var ctl: Controller
    @EnvironmentObject var store: Store
    @EnvironmentObject var meter: AudioMeter

    var body: some View {
        VStack(spacing: 0) {
            let rows = IslandLayout.historyRows(ctl)
            if rows > 0 {
                VStack(spacing: 0) {
                    ForEach(store.entries.prefix(rows)) { e in IslandHistoryRow(text: e.text) }
                }
                .padding(.top, 6)
                Divider().overlay(Color.white.opacity(0.08)).padding(.top, 4)
            }
            HStack(spacing: 10) {
                status
                Spacer(minLength: 8)
                actions
            }
            .frame(height: IslandLayout.controls)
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
            if let app = ctl.targetApp {
                AppBadge(app: app)
            }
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
            } else {
                GlowDot(color: .green, pulsing: false)
                Text("Ready").foregroundStyle(.white.opacity(0.7))
                Text("Click to paste, Shift-click to copy")
                    .font(.system(size: 11, design: .rounded)).foregroundStyle(.white.opacity(0.35))
                    .lineLimit(1)
                    .opacity(IslandLayout.historyRows(ctl) > 0 ? 1 : 0)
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
            IslandButton(symbol: "clock.arrow.circlepath", help: "History") { HistoryWindow.shared.show() }
            IslandButton(symbol: "mic.fill", help: "Start dictation", prominent: true) { ctl.toggle() }
                .disabled(!ctl.connected)
                .opacity(ctl.connected ? 1 : 0.35)
        }
    }
}

/// One recent transcript. Click pastes it, Shift-click copies it.
private struct IslandHistoryRow: View {
    @EnvironmentObject var ctl: Controller
    let text: String
    @State private var over = false

    var body: some View {
        Button {
            if NSEvent.modifierFlags.contains(.shift) { ctl.copy(text) } else { ctl.paste(text) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "text.quote").font(.system(size: 10)).foregroundStyle(.white.opacity(0.35))
                Text(text).lineLimit(1).truncationMode(.tail)
                    .foregroundStyle(.white.opacity(over ? 0.95 : 0.7))
                Spacer(minLength: 0)
                Image(systemName: "arrow.turn.down.left").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(over ? 0.6 : 0))
            }
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .padding(.horizontal, 8)
            .frame(height: IslandLayout.row)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(over ? 0.08 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(.easeOut(duration: 0.12)) { over = h } }
    }
}

/// Icon and name of the app the transcript goes to.
private struct AppBadge: View {
    let app: NSRunningApplication
    var body: some View {
        HStack(spacing: 5) {
            if let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 14, height: 14) }
            Text(app.localizedName ?? "").font(.system(size: 11, design: .rounded))
                .foregroundStyle(.white.opacity(0.5)).lineLimit(1)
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

/// A small traveling wave while ChatGPT transcribes.
private struct MiniWave: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(Brand.gradient)
                        .frame(width: 2.5, height: 4 + 8 * (0.5 + 0.5 * sin(t * 6 - Double(i) * 0.8)))
                }
            }
            .frame(height: 14)
        }
    }
}
