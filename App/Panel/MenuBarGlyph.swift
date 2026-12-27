import AppKit
import SwiftUI

/// The drawing in the menu bar: a trackpad with its edge lit around the top right corner, like the app icon.
/// While the panel is open, the trackpad is an outline, and the lit edge is a bar inside it on the right.
final class MenuBarGlyph {
    /// Called for every step of the animation.
    var onChange: (() -> Void)?
    private(set) var image = MenuBarGlyph.draw(0)

    /// From the normal icon (0) to the one for the open panel (1), and how fast that changes per second.
    private var progress = 0.0
    private var speed = 0.0
    private var timer: Timer?

    /// Starts from what is in the menu bar at that moment, so a quick second click turns it around smoothly.
    func show(isOpen: Bool) {
        timer?.invalidate()
        timer = nil
        let goal = isOpen ? 1.0 : 0.0
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return finish(at: goal) }

        // Apple's spring without a bounce. The number is its response in seconds.
        let rate = 2 * Double.pi / (isOpen ? 0.42 : 0.36)
        let distance = progress - goal
        let push = speed + rate * distance
        // Opening the panel keeps the app busy for a moment. The clock starts with the first step after that.
        var start: TimeInterval?
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = CACurrentMediaTime()
                let time = now - (start ?? now)
                start = start ?? now
                let rest = exp(-rate * time)
                self.progress = goal + (distance + push * time) * rest
                self.speed = (push - rate * (distance + push * time)) * rest
                if time > 0.1, abs(self.progress - goal) < 0.002 {
                    self.finish(at: goal)
                } else {
                    self.image = Self.draw(min(max(self.progress, 0), 1))
                    self.onChange?()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func finish(at goal: Double) {
        timer?.invalidate()
        timer = nil
        progress = goal
        speed = 0
        image = Self.draw(goal)
        onChange?()
    }

    // MARK: - Drawing

    private static func draw(_ progress: Double) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let move = ease(progress, from: 0.1, to: 1)
            func between(_ closed: Double, _ open: Double) -> Double { closed + (open - closed) * move }

            let pad = CGRect(x: 1, y: between(6, 3), width: between(12.5, 16), height: between(9.5, 12))
            let radius = between(2.5, 3.75)
            context.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: pad).cgPath)
            // It opens from the right, where the edge comes in, and leaves an outline of 1.5 points.
            var opening = pad.insetBy(dx: 1.5, dy: 1.5)
            opening.origin.x += opening.width * (1 - move)
            opening.size.width *= move
            if move > 0 {
                let inner = min(radius - 1.5, opening.width / 2)
                context.addPath(RoundedRectangle(cornerRadius: inner, style: .continuous).path(in: opening).cgPath)
            }
            context.fillPath(using: .evenOdd)

            // Around the corner the edge keeps the same distance to the trackpad: its radius is the trackpad's
            // plus the gap and half its own width.
            let edge = edge(
                left: between(7, 8.8), right: between(16, 12.875), top: between(3.5, 4), bottom: between(12.25, 10.875),
                radius: between(5, 2), withoutTop: ease(progress, from: 0, to: 0.75)
            )
            // Where the edge crosses the trackpad's outline, it is clear.
            context.setBlendMode(.xor)
            context.setLineWidth(between(2, 2.75))
            context.setLineCap(.round)
            context.addPath(edge)
            context.strokePath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "GlassEdge"
        return image
    }

    /// A line from the top, around the corner, to the right side. `withoutTop` takes away everything but the
    /// straight part at the side (1).
    private static func edge(
        left: Double, right: Double, top: Double, bottom: Double, radius: Double, withoutTop: Double
    ) -> CGPath {
        // Apple's continuous corner with a radius of 1: how far each point is from the corner, on the way in and out.
        let bend: [(Double, Double)] = [
            (1.528665, 0), (1.08849, 0), (0.868407, 0), (0.631494, 0.074911), (0.372824, 0.16906),
            (0.16906, 0.372824), (0.074911, 0.631494), (0, 0.868407), (0, 1.08849), (0, 1.528665),
        ]
        let bendLength = 2.62074
        let points = bend.map { CGPoint(x: right - $0.0 * radius, y: top + $0.1 * radius) }
        var path = Path()
        path.move(to: CGPoint(x: left, y: top))
        path.addLine(to: points[0])
        for i in [1, 4, 7] { path.addCurve(to: points[i + 2], control1: points[i], control2: points[i + 1]) }
        path.addLine(to: CGPoint(x: right, y: bottom))

        let topAndCorner = points[0].x - left + bendLength * radius
        let length = topAndCorner + bottom - points[9].y
        return path.trimmedPath(from: withoutTop * topAndCorner / length, to: 1).cgPath
    }

    private static func ease(_ value: Double, from: Double, to: Double) -> Double {
        let x = min(max((value - from) / (to - from), 0), 1)
        return x * x * (3 - 2 * x)
    }
}
