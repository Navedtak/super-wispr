import AppKit

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let cleanupItem: NSMenuItem

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        cleanupItem = NSMenuItem(
            title: "Clean up my speech",
            action: #selector(toggleCleanup),
            keyEquivalent: ""
        )
        super.init()

        setIcon(recording: false)
        statusItem.button?.toolTip = "Super Wispr — hold \(HotkeyStore.current.display) to dictate"

        let menu = NSMenu()
        menu.delegate = self

        cleanupItem.target = self
        menu.addItem(cleanupItem)
        menu.addItem(.separator())

        let historyItem = NSMenuItem(title: "History…", action: #selector(openHistory), keyEquivalent: "h")
        historyItem.target = self
        menu.addItem(historyItem)

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Super Wispr", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu

        AppState.shared.onRecordingStateChange = { [weak self] recording in
            self?.setIcon(recording: recording)
        }
    }

    private func setIcon(recording: Bool) {
        let name = recording ? "waveform" : "mic.fill"
        statusItem.button?.image = NSImage(
            systemSymbolName: name,
            accessibilityDescription: "Super Wispr"
        )
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        cleanupItem.state = AppState.shared.cleanupEnabled ? .on : .off
        statusItem.button?.toolTip = "Super Wispr — hold \(HotkeyStore.current.display) to dictate"
    }

    @objc private func toggleCleanup() {
        AppState.shared.cleanupEnabled.toggle()
    }

    @objc private func openHistory() {
        WindowManager.shared.showHistory()
    }

    @objc private func openSettings() {
        WindowManager.shared.showSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
