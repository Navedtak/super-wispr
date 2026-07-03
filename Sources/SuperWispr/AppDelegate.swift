import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBar: StatusBarController?
    private var hotkeyMonitor: HotkeyMonitor?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusBar = StatusBarController()

        let monitor = HotkeyMonitor(
            onPress: { AppState.shared.hotkeyDown() },
            onRelease: { AppState.shared.hotkeyUp() }
        )
        monitor.start()
        hotkeyMonitor = monitor
        AppState.shared.hotkeyMonitor = monitor

        Permissions.runFirstLaunchChecks()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // Clicking the Dock icon opens the history window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            WindowManager.shared.showHistory()
        }
        return true
    }
}
