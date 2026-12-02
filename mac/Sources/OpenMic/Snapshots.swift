import AppKit
import SwiftUI

/// Renders README screenshots from real views, then quits.
/// Usage: OPENMIC_SNAPSHOTS=docs/screenshots ~/Applications/OpenMic.app/Contents/MacOS/OpenMic
/// Uses whatever history is on disk, so load sample data first.
@MainActor
enum Snapshots {
    static var dir: String? { ProcessInfo.processInfo.environment["OPENMIC_SNAPSHOTS"] }

    static func run(store: Store, ctl: Controller) {
        guard let dir else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        ctl.connected = true
        ctl.axTrusted = true

        func shot<V: View>(_ name: String, width: CGFloat, height: CGFloat? = nil, radius: CGFloat = 12, @ViewBuilder _ view: () -> V) {
            let root = view()
                .environmentObject(store).environmentObject(ctl).environmentObject(ctl.meter)
                .frame(width: width)
                .frame(height: height)
                .background(Color(nsColor: .windowBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.white.opacity(0.1)))
                .environment(\.colorScheme, .dark)
            save(root, name: name, dir: dir)
        }

        shot("panel", width: 360) { PanelView() }
        ctl.state = .recording(since: Date().addingTimeInterval(-12))
        ctl.meter.simulate()
        shot("panel-recording", width: 360) { PanelView() }
        ctl.state = .idle
        shot("history", width: 1000, height: 800, radius: 10) { HistoryView() }
        shot("history-wide", width: 1800, height: 1050, radius: 10) { HistoryView() }
        MainNav.shared.page = .general
        shot("settings-general", width: 1000, height: 640, radius: 10) { HistoryView() }
        MainNav.shared.page = nil
        // Setup window with step 1 done and step 2 active.
        ctl.connected = false
        shot("onboarding", width: 560, radius: 10) { OnboardingView(close: {}) }
        ctl.connected = true

        let phases: [(String, PillPhase)] = [
            ("pill-standby", .standby(openingTab: false)),
            ("pill-listening", .listening(since: Date().addingTimeInterval(-7))),
            ("pill-transcribing", .transcribing),
            ("pill-pasted", .pasted),
        ]
        for (name, phase) in phases {
            save(Pill(phase: phase).environmentObject(ctl.meter).fixedSize().padding(20), name: name, dir: dir)
        }
        Demo.render(to: URL(fileURLWithPath: dir).appendingPathComponent("demo.gif"))
        exit(0)
    }

    private static func save<V: View>(_ view: V, name: String, dir: String) {
        let host = NSHostingView(rootView: view)
        // Animated views would otherwise resize the window every frame and trip AppKit's layout loop.
        host.sizingOptions = []
        host.setFrameSize(host.fittingSize)
        let win = NSWindow(contentRect: NSRect(origin: NSPoint(x: -10000, y: -10000), size: host.fittingSize),
                           styleMask: [.borderless], backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.contentView = host
        win.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        win.orderOut(nil)
        print("wrote \(url.path)")
    }
}
