import AppKit
import EdgeKit

/// What a swipe on an app in the Dock does: up shows its windows, down hides it, and left and right go
/// through its windows.
nonisolated enum DockSwipe {
    @concurrent static func perform(_ direction: SwipeTracker.Direction, on item: AXElement) async {
        guard let url = item.url,
              let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleURL?.path == url.path })
        else { return }

        switch direction {
        case .up:
            // The same as "Show All Windows" in the Dock's own menu.
            if !item.perform("AXShowExpose") {
                AXElement.application(app.processIdentifier).bringToFront()
                await DockCommand.appWindows.send()
            }
        case .down:
            app.hide()
        case .left, .right:
            showNextWindow(of: app, at: url, step: direction == .right ? 1 : -1)
        case .upLeft, .upRight, .downLeft, .downRight:
            break
        }
    }

    private static func showNextWindow(of app: NSRunningApplication, at url: URL, step: Int) {
        let element = AXElement.application(app.processIdentifier)
        // Raising a window changes the order of all of them, so go by when they were opened instead.
        let windows = element.windows
            .compactMap { window in window.windowID.map { (id: $0, element: window) } }
            .filter { !$0.element.isMinimized }
            .sorted { $0.id < $1.id }
        guard app.isActive, windows.count > 1,
              let current = windows.firstIndex(where: { $0.id == element.focusedWindow?.windowID })
        else {
            // Like a click on the icon: comes to the front, and opens a window if there is none.
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            return
        }
        windows[(current + step + windows.count) % windows.count].element.raise()
    }
}
