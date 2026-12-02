import AppKit

/// While a recording runs, Return or keypad Enter stops it and pastes, and the key never reaches
/// the active app. Uses an event tap, which can swallow keys (an NSEvent monitor only sees them).
/// The tap exists only while recording, so Enter works as normal at every other time.
@MainActor
final class EnterKey {
    static let returnKey: Int64 = 36
    static let keypadEnter: Int64 = 76

    var onEnter: (() -> Void)?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    /// The key-up that belongs to a swallowed key-down, swallowed too.
    fileprivate var swallowUp: Int64?

    var isActive: Bool { tap != nil }

    func setActive(_ on: Bool) {
        if on == isActive { return }
        on ? install() : remove()
    }

    private func install() {
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: CGEventMask(mask), callback: enterTapCallback,
                                        userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = t
        source = CFMachPortCreateRunLoopSource(nil, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
    }

    private func remove() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        tap = nil
        source = nil
        swallowUp = nil
    }

    fileprivate func reenable() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
    }
}

/// Runs on the main run loop, so it may touch the main-actor `EnterKey`.
private func enterTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                              info: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let info else { return Unmanaged.passUnretained(event) }
    let me = Unmanaged<EnterKey>.fromOpaque(info).takeUnretainedValue()
    return MainActor.assumeIsolated {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            me.reenable()
            return Unmanaged.passUnretained(event)
        case .keyDown:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            // Plain Enter only: Shift+Enter, Option+Enter and others pass through as typed.
            let mods = event.flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand])
            guard code == EnterKey.returnKey || code == EnterKey.keypadEnter, mods.isEmpty else {
                return Unmanaged.passUnretained(event)
            }
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                me.swallowUp = code
                DispatchQueue.main.async { me.onEnter?() }
            }
            return nil
        case .keyUp:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            if me.swallowUp == code { me.swallowUp = nil; return nil }
            return Unmanaged.passUnretained(event)
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}
