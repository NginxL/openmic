import AppKit

/// Watches the chosen dictation key globally. Needs the Accessibility permission.
final class Hotkey {
    static let escape: UInt16 = 53

    var onDown: (() -> Void)?
    var onUp: ((TimeInterval) -> Void)?
    /// Another key was pressed while Right Option was held (typing a special character).
    var onChord: (() -> Void)?
    var onEscape: (() -> Void)?
    /// Shift was held when the dictation key went down.
    var onRepaste: (() -> Void)?

    private var monitors: [Any] = []
    private var isDown = false
    private var repasteDown = false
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
        case .flagsChanged where e.keyCode == Prefs.hotkey.keyCode:
            let down = e.modifierFlags.contains(Prefs.hotkey.flag)
            if down && !isDown && !repasteDown && e.modifierFlags.contains(.shift) {
                repasteDown = true
                onRepaste?()
            } else if !down && repasteDown {
                repasteDown = false
            } else if down && !isDown && !repasteDown {
                isDown = true
                downAt = Date()
                onDown?()
            } else if !down && isDown {
                isDown = false
                onUp?(Date().timeIntervalSince(downAt))
            }
        case .flagsChanged where isDown, .keyDown where isDown:
            // A password prompt or other secure input can swallow the key-up. If the key is no longer
            // held, forget the press instead of treating this key as a chord that cancels the recording.
            if e.modifierFlags.contains(Prefs.hotkey.flag) { onChord?() } else { isDown = false }
        case .keyDown where e.keyCode == Hotkey.escape:
            onEscape?()
        default:
            break
        }
    }
}
