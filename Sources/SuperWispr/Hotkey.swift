import AppKit

/// A hold-to-talk shortcut: either modifiers + a key (e.g. ⌃⇧A)
/// or modifiers only (e.g. fn).
struct Hotkey: Codable, Equatable {
    var keyCode: UInt16?   // nil = modifier-only shortcut
    var modifiersRaw: UInt
    var display: String

    var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiersRaw) }

    static let relevantModifiers: NSEvent.ModifierFlags = [.control, .shift, .option, .command, .function]

    static let defaultHotkey = Hotkey(
        keyCode: 0, // "A" on standard layouts
        modifiersRaw: NSEvent.ModifierFlags([.control, .shift]).rawValue,
        display: "⌃⇧A"
    )
}

enum HotkeyStore {
    private static let defaultsKey = "hotkey"
    private static var cached: Hotkey?

    static var current: Hotkey {
        if let cached { return cached }
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let hotkey = try? JSONDecoder().decode(Hotkey.self, from: data) {
            cached = hotkey
            return hotkey
        }
        return .defaultHotkey
    }

    static func set(_ hotkey: Hotkey) {
        cached = hotkey
        if let data = try? JSONEncoder().encode(hotkey) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    static func symbols(for flags: NSEvent.ModifierFlags) -> String {
        var result = ""
        if flags.contains(.function) { result += "fn" }
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.shift) { result += "⇧" }
        if flags.contains(.command) { result += "⌘" }
        return result
    }

    static func keyName(keyCode: UInt16, event: NSEvent?) -> String {
        let special: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋",
            115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        ]
        if let name = special[keyCode] { return name }
        if let chars = event?.charactersIgnoringModifiers, !chars.isEmpty {
            return chars.uppercased()
        }
        return "Key\(keyCode)"
    }
}
