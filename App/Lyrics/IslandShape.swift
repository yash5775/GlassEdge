import CoreGraphics

/// The black shape that hangs from the top of the screen, or floats below the menu bar where there is no notch.
/// Its corners are the continuous ones SwiftUI draws, which the notch and the Dynamic Island have too. They're
/// drawn here so that the shape always has the same steps, and one can turn into another.
struct IslandShape: Equatable {
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    /// The size of the corners that lead into the edge of the screen. 0 for a shape that floats.
    var ear: CGFloat = 0

    /// - Parameter top: The middle of its top edge. The path is made for coordinates that go down.
    func path(from top: CGPoint) -> CGPath {
        let path = CGMutablePath()
        let left = top.x - width / 2, right = top.x + width / 2, bottom = top.y + height
        let up = CGVector(dx: 0, dy: -1), down = CGVector(dx: 0, dy: 1)
        let toLeft = CGVector(dx: -1, dy: 0), toRight = CGVector(dx: 1, dy: 0)
        // Two corners share each side of a shape that floats.
        let room = ear > 0 ? .infinity : height / 2

        if ear > 0 {
            path.move(to: CGPoint(x: left - Self.reach * ear, y: top.y))
            path.addCorner(CGPoint(x: right, y: top.y), from: toRight, to: down, radius: ear)
        } else {
            path.move(to: top)
            path.addCorner(CGPoint(x: right, y: top.y), from: toLeft, to: down, radius: radius, roomAfter: room)
        }
        path.addCorner(CGPoint(x: right, y: bottom), from: up, to: toLeft, radius: radius, roomBefore: room)
        path.addCorner(CGPoint(x: left, y: bottom), from: toRight, to: up, radius: radius, roomAfter: room)
        if ear > 0 {
            path.addCorner(CGPoint(x: left, y: top.y), from: down, to: toLeft, radius: ear)
        } else {
            path.addCorner(CGPoint(x: left, y: top.y), from: down, to: toRight, radius: radius, roomBefore: room)
        }
        path.closeSubpath()
        return path
    }

    /// Where a continuous corner starts to bend, in radii. A round one starts at 1.
    fileprivate static let reach: CGFloat = 1.52866
}

private extension CGMutablePath {
    /// - Parameters:
    ///   - before: Points from the corner to where the line comes from.
    ///   - after: Points from the corner to where the line goes.
    ///   - roomBefore: How long that side can be. The bend gets tighter on short sides, as it does in a capsule.
    func addCorner(
        _ corner: CGPoint, from before: CGVector, to after: CGVector, radius: CGFloat,
        roomBefore: CGFloat = .infinity, roomAfter: CGFloat = .infinity
    ) {
        func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
            CGPoint(
                x: corner.x + (before.dx * a + after.dx * b) * radius,
                y: corner.y + (before.dy * a + after.dy * b) * radius
            )
        }
        func bend(_ room: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
            let start = max(1, min(IslandShape.reach, room / radius))
            let share = (start - 1) / (IslandShape.reach - 1)
            return (start, 0.96 + 0.12849 * share, 0.82 + 0.04841 * share)
        }
        let (a1, a2, a3) = bend(roomBefore), (b1, b2, b3) = bend(roomAfter)
        addLine(to: point(a1, 0))
        addCurve(to: point(0.63149, 0.07491), control1: point(a2, 0), control2: point(a3, 0))
        addCurve(to: point(0.07491, 0.63149), control1: point(0.37282, 0.16906), control2: point(0.16906, 0.37282))
        addCurve(to: point(0, b1), control1: point(0, b3), control2: point(0, b2))
    }
}
