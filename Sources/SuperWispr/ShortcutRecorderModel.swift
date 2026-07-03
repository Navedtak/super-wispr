import AppKit
import SwiftUI

/// Captures a new hold-to-talk shortcut from the Settings window.
/// While capturing, the global hotkey tap is paused so re-recording the
/// current shortcut doesn't start a dictation.
@MainActor
final class ShortcutRecorderModel: ObservableObject {
    @Published var display = HotkeyStore.current.display
    @Published var recording = false

    private var monitor: Any?
    private var accumulated: NSEvent.ModifierFlags = []

    func begin() {
        guard !recording else { return }
        recording = true
        accumulated = []
        AppState.shared.hotkeyMonitor?.isPaused = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event) ? nil : event
        }
    }

    func cancel() {
        finish(with: nil)
    }

    func reset() {
        HotkeyStore.set(.defaultHotkey)
        display = Hotkey.defaultHotkey.display
    }

    /// Returns true if the event was consumed.
    private func handle(_ event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(Hotkey.relevantModifiers)

        if event.type == .keyDown {
            if event.keyCode == 53 && mods.isEmpty { // esc cancels
                finish(with: nil)
                return true
            }
            // A bare key would fire on normal typing; require a modifier.
            guard !mods.isEmpty else { return true }
            let name = HotkeyStore.keyName(keyCode: event.keyCode, event: event)
            finish(with: Hotkey(
                keyCode: event.keyCode,
                modifiersRaw: mods.rawValue,
                display: HotkeyStore.symbols(for: mods) + name
            ))
            return true
        }

        // flagsChanged: build up modifiers; capture a modifier-only shortcut
        // when they're all released without a key press.
        if mods.isEmpty {
            let combo = accumulated
            // A single plain modifier (⌃, ⇧, ⌥, ⌘) would clash with normal
            // use; allow it only for fn or 2+ modifier combos.
            if combo.contains(.function) || comboCount(combo) >= 2 {
                finish(with: Hotkey(
                    keyCode: nil,
                    modifiersRaw: combo.rawValue,
                    display: HotkeyStore.symbols(for: combo)
                ))
            } else {
                accumulated = []
            }
        } else {
            accumulated.formUnion(mods)
        }
        return true
    }

    private func comboCount(_ flags: NSEvent.ModifierFlags) -> Int {
        [NSEvent.ModifierFlags.control, .shift, .option, .command, .function]
            .filter { flags.contains($0) }
            .count
    }

    private func finish(with hotkey: Hotkey?) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        accumulated = []
        AppState.shared.hotkeyMonitor?.isPaused = false
        if let hotkey {
            HotkeyStore.set(hotkey)
            display = hotkey.display
        }
    }
}
