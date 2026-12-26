import AppKit

/// Shows where a window will go while two fingers are still on the trackpad. Made to look like the
/// preview macOS shows when a window is dragged to the edge of the screen.
final class TargetPreview {
    private var panel: NSPanel?

    /// - Parameter window: Where the window is now. The preview grows out of it.
    func show(_ frame: CGRect, from window: CGRect) {
        let frame = Display.flip(frame).insetBy(dx: 4, dy: 4)
        let panel = panel ?? makePanel()
        self.panel = panel
        let isMoving = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if !panel.isVisible || panel.alphaValue == 0 {
            panel.alphaValue = 0
            panel.setFrame(isMoving ? Display.flip(window) : frame, display: true)
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            panel.animator().alphaValue = 1
            if isMoving { panel.animator().setFrame(frame, display: true) } else { panel.setFrame(frame, display: true) }
        }
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated { if panel.alphaValue == 0 { panel.orderOut(nil) } }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = Backdrop.make(cornerRadius: 14)
        return panel
    }
}
