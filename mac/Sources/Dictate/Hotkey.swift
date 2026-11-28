import AppKit

/// Watches Right Option globally. Needs the Accessibility permission.
final class Hotkey {
    static let rightOption: UInt16 = 61
    static let escape: UInt16 = 53

    var onDown: (() -> Void)?
    var onUp: ((TimeInterval) -> Void)?
    /// Another key was pressed while Right Option was held (typing a special character).
    var onChord: (() -> Void)?
    var onEscape: (() -> Void)?

    private var monitors: [Any] = []
    private var isDown = false
    private var downAt = Date()

    func start() {
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        if let g = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(g)
        }
        if let l = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] in self?.handle($0); return $0 }) {
            monitors.append(l)
        }
    }

    /// Re-register after the Accessibility permission is granted.
    func restart() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        start()
    }

    private func handle(_ e: NSEvent) {
        switch e.type {
        case .flagsChanged where e.keyCode == Hotkey.rightOption:
            let down = e.modifierFlags.contains(.option)
            if down && !isDown {
                isDown = true
                downAt = Date()
                onDown?()
            } else if !down && isDown {
                isDown = false
                onUp?(Date().timeIntervalSince(downAt))
            }
        case .flagsChanged where isDown:
            onChord?()
        case .keyDown where isDown:
            onChord?()
        case .keyDown where e.keyCode == Hotkey.escape:
            onEscape?()
        default:
            break
        }
    }
}
