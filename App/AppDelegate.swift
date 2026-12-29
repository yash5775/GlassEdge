import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var icon: MenuBarIcon?

    static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = MenuBarIcon(model: model)
        self.icon = icon
        model.onAccess = { icon.openPanel() }
        model.start()

        if !model.hasAccess || !model.isSetUp || CommandLine.arguments.contains(Updater.updatedArgument) {
            // The icon needs a moment to find its place in the menu bar.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { icon.openPanel() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }

    /// Opened again while it's already running, for example because the icon has no room in the menu bar.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        icon?.openPanel()
        return false
    }
}
