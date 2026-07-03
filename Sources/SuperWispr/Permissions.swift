import AppKit
import ApplicationServices
import AVFoundation

@MainActor
enum Permissions {
    static var micGranted: Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    static var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    static func runFirstLaunchChecks() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
        case .denied, .restricted:
            showMicAlert()
        default:
            break
        }

        if !AXIsProcessTrusted() {
            // Ask macOS to show its own prompt, and explain exactly what to enable.
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
            showAccessibilityAlert()
        }
    }

    static func showMicAlert() {
        let alert = NSAlert()
        alert.messageText = "Super Wispr needs the Microphone"
        alert.informativeText = """
        Super Wispr records your voice while you hold your dictation shortcut (\(HotkeyStore.current.display)), but microphone access is off.

        Turn it on here:
        System Settings → Privacy & Security → Microphone → enable “Super Wispr”.

        Then press and hold \(HotkeyStore.current.display) to dictate.
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            open(pane: "Privacy_Microphone")
        }
    }

    static func showAccessibilityAlert() {
        let alert = NSAlert()
        alert.messageText = "Super Wispr needs Accessibility"
        alert.informativeText = """
        Accessibility lets Super Wispr watch for your dictation shortcut (\(HotkeyStore.current.display)) and type the finished text into other apps.

        Turn it on here:
        System Settings → Privacy & Security → Accessibility → enable “Super Wispr”.

        (If Super Wispr isn’t in the list, click “+” and add it, or relaunch the app after enabling.)
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            open(pane: "Privacy_Accessibility")
        }
    }

    private static func open(pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
