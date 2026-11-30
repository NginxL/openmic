import AppKit
import SwiftUI

/// Borderless, click-through panel at the bottom center of the screen that hosts the status pill.
final class OverlayWindow {
    private let panel: NSPanel
    private let size = NSSize(width: 480, height: 130)

    @MainActor
    init(controller: Controller) {
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: PillHost().environmentObject(controller).environmentObject(controller.meter))
        reposition()
        panel.orderFrontRegardless()
    }

    /// Moves the pill to the screen under the mouse.
    func reposition() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let vf = screen?.visibleFrame else { return }
        let x: CGFloat, y: CGFloat
        switch Prefs.pillPosition {
        case "top": x = vf.midX - size.width / 2; y = vf.maxY - size.height - 8
        case "bottomLeft": x = vf.minX - 40; y = vf.minY
        case "bottomRight": x = vf.maxX - size.width + 40; y = vf.minY
        default: x = vf.midX - size.width / 2; y = vf.minY
        }
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

struct PillHost: View {
    @EnvironmentObject var ctl: Controller

    var body: some View {
        ZStack {
            if let phase = ctl.pillPhase, !ctl.islandActive || (Prefs.pillWithIsland && phase.key == "listening") {
                Pill(phase: phase)
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                    .id(phase.key)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.35, dampingFraction: 0.78), value: ctl.pillPhase?.key)
    }
}

enum PillPhase: Equatable {
    /// `standby`: the mic is not live yet, so the pill shows text and no waveform.
    case standby(openingTab: Bool), listening(since: Date), transcribing, pasted, copied, error(String)
    var key: String {
        switch self {
        case .standby: return "standby"
        case .listening: return "listening"
        case .copied: return "copied"
        case .transcribing: return "transcribing"
        case .pasted: return "pasted"
        case .error: return "error"
        }
    }
}

struct Pill: View {
    let phase: PillPhase
    @EnvironmentObject var meter: AudioMeter

    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.horizontal, 18)
            .frame(height: 46)
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(Color.black.opacity(0.72))
                }
                .overlay(Capsule().strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1))
                .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
            )
            .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .standby(let openingTab):
            StandbyBars()
            Text(openingTab ? "Opening ChatGPT…" : "Starting mic…")
                .font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.8))
        case .listening(let since):
            PulsingDot()
            LiveBars(levels: meter.levels.map { min(1, sqrt($0) * 1.2) }, height: 24)
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                Text(Format.clock(ctx.date.timeIntervalSince(since)))
                    .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.9))
            }
        case .transcribing:
            ThinkingBars()
            Text("Transcribing").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
        case .copied:
            Image(systemName: "doc.on.clipboard.fill").foregroundStyle(.green).font(.system(size: 17))
            Text("Copied").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
        case .pasted:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 18))
            Text("Pasted").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
        case .error(let msg):
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.system(size: 16))
            Text(msg).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
                .lineLimit(1).frame(maxWidth: 340)
        }
    }
}

struct PulsingDot: View {
    @State private var on = false
    var body: some View {
        Circle().fill(Color.red).frame(width: 8, height: 8)
            .opacity(on ? 1 : 0.35)
            .animation(.easeInOut(duration: 0.8).repeatForever(), value: on)
            .onAppear { on = true }
    }
}

/// Bars driven by the real mic level.
struct LiveBars: View {
    let levels: [CGFloat]
    var height: CGFloat = 22
    var color: Color = .white

    var body: some View {
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(levels.indices, id: \.self) { i in
                Capsule().fill(color.opacity(0.9))
                    .frame(width: 3, height: max(3, levels[i] * height))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.12), value: levels)
    }
}

/// Flat grey bars with a slow breathing glow while the mic gets ready.
struct StandbyBars: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let a = 0.25 + 0.15 * sin(ctx.date.timeIntervalSinceReferenceDate * 3)
            HStack(spacing: 2.5) {
                ForEach(0..<AudioMeter.barCount, id: \.self) { _ in
                    Capsule().fill(Color.white.opacity(a)).frame(width: 3, height: 3)
                }
            }
            .frame(height: 22)
        }
    }
}

/// A traveling wave while ChatGPT transcribes.
struct ThinkingBars: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2.5) {
                ForEach(0..<7, id: \.self) { i in
                    let h = 5 + 11 * (0.5 + 0.5 * sin(t * 6 - Double(i) * 0.7))
                    Capsule().fill(Brand.gradient).frame(width: 3, height: h)
                }
            }
            .frame(height: 18)
        }
    }
}
