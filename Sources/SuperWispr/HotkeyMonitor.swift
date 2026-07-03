import AppKit
import CoreGraphics

/// Watches the user's hold-to-talk shortcut system-wide via a CGEventTap
/// (requires Accessibility). Unlike a passive monitor, the tap *swallows*
/// the shortcut's key events so they never reach the focused app.
final class HotkeyMonitor {
    private let onPress: () -> Void
    private let onRelease: () -> Void

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryTimer: Timer?
    private var pressed = false

    /// The shortcut recorder pauses global handling while capturing a new combo.
    var isPaused = false

    init(onPress: @escaping () -> Void, onRelease: @escaping () -> Void) {
        self.onPress = onPress
        self.onRelease = onRelease
    }

    func start() {
        // Tap creation fails until Accessibility + Input Monitoring are granted; retry quietly.
        if createTap() {
            NSLog("SuperWispr: hotkey tap active")
        } else {
            NSLog("SuperWispr: hotkey tap needs Accessibility + Input Monitoring — retrying")
            retryTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] timer in
                guard let self else { timer.invalidate(); return }
                if self.createTap() {
                    NSLog("SuperWispr: hotkey tap active")
                    timer.invalidate()
                    self.retryTimer = nil
                }
            }
        }
    }

    func stop() {
        retryTimer?.invalidate()
        retryTimer = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        tap = nil
        runLoopSource = nil
    }

    private func createTap() -> Bool {
        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
                return monitor.handle(type: type, event: event) ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    /// Returns true if the event should be swallowed.
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        if isPaused {
            if pressed { pressed = false; fire(onRelease) }
            return false
        }

        let hotkey = HotkeyStore.current
        let flags = NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))
            .intersection(Hotkey.relevantModifiers)
        let required = hotkey.modifiers.intersection(Hotkey.relevantModifiers)

        if let hotKeyCode = hotkey.keyCode {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            switch type {
            case .keyDown:
                if keyCode == hotKeyCode && flags == required {
                    if !pressed {
                        pressed = true
                        fire(onPress)
                    }
                    return true // swallow initial press and autorepeats
                }
            case .keyUp:
                if pressed && keyCode == hotKeyCode {
                    pressed = false
                    fire(onRelease)
                    return true
                }
            case .flagsChanged:
                // Modifier released before the key: stop recording.
                if pressed && !flags.isSuperset(of: required) {
                    pressed = false
                    fire(onRelease)
                }
            default:
                break
            }
        } else {
            // Modifier-only shortcut (e.g. fn): held while all modifiers are down.
            if type == .flagsChanged {
                let active = !required.isEmpty && flags.isSuperset(of: required)
                if active != pressed {
                    pressed = active
                    fire(active ? onPress : onRelease)
                }
            }
        }
        return false
    }

    private func fire(_ callback: @escaping () -> Void) {
        DispatchQueue.main.async(execute: callback)
    }

    deinit { stop() }
}
