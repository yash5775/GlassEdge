import AppKit

/// Grows the panel out of the menu bar icon, and shrinks it back into the icon.
///
/// Both ways start from what is on screen at that moment, so a click in the middle turns the panel around
/// without a jump.
final class PanelMotion {
    /// How small the panel is when it leaves the icon and when it goes back.
    private static let smallest: CGFloat = 0.86

    private let panel: NSPanel
    /// The middle of the icon, on the screen.
    private var icon = CGPoint.zero
    private var isOpening = false

    init(panel: NSPanel) {
        self.panel = panel
    }

    func open(from icon: CGPoint) {
        self.icon = icon
        isOpening = true
        if !panel.isVisible {
            panel.alphaValue = 0
            show(scale: Self.smallest)
        }
        panel.makeKeyAndOrderFront(nil)

        // Apple's spring without a bounce, 0.32 seconds to respond.
        let spring = CASpringAnimation()
        let speed = 2 * Double.pi / 0.32
        spring.mass = 1
        spring.stiffness = speed * speed
        spring.damping = 2 * speed
        spring.duration = spring.settlingDuration
        move(to: 1, with: spring)
        fade(to: 1, during: 0.14)
    }

    func close() {
        isOpening = false
        let shrink = CABasicAnimation()
        shrink.duration = 0.2
        shrink.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
        move(to: Self.smallest, with: shrink)
        fade(to: 0, during: 0.2) { [weak self] in
            guard let self, !isOpening else { return }
            panel.orderOut(nil)
        }
    }

    private func move(to scale: CGFloat, with animation: CABasicAnimation) {
        guard let layer = panel.contentView?.layer else { return }
        let start = (layer.presentation() ?? layer).transform
        show(scale: scale)
        animation.keyPath = "transform"
        animation.fromValue = start
        animation.toValue = layer.transform
        layer.add(animation, forKey: "motion")
    }

    /// Scales the panel around the icon, so that the icon is where it comes from and where it goes.
    private func show(scale: CGFloat) {
        guard let view = panel.contentView, let layer = view.layer else { return }
        let scale = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : scale
        let size = layer.bounds.size
        let x = icon.x - panel.frame.minX - size.width * layer.anchorPoint.x
        let y = icon.y - panel.frame.minY - size.height * layer.anchorPoint.y
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.removeAnimation(forKey: "motion")
        layer.transform = CATransform3DScale(
            CATransform3DMakeTranslation(x * (1 - scale), y * (1 - scale), 0), scale, scale, 1
        )
        CATransaction.commit()
    }

    private func fade(to alpha: CGFloat, during duration: TimeInterval, then finish: (@MainActor @Sendable () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { finish?() }
        }
    }
}
