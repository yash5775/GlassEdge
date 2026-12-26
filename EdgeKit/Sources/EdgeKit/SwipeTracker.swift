import CoreGraphics

/// Follows a two-finger swipe and says which of eight directions it currently points in.
public struct SwipeTracker: Sendable {
    public enum Direction: Sendable, CaseIterable {
        case up, down, left, right
        case upLeft, upRight, downLeft, downRight
    }

    /// Travel, in points, before a direction is chosen. Sliding back inside it cancels.
    static let threshold: CGFloat = 40
    /// The swipe never counts for more than this, so sliding back takes effect right away.
    static let reach: CGFloat = 90
    /// Extra angle, in degrees, needed to leave the current direction. Stops flicker on the borders.
    static let stickiness: CGFloat = 6

    private let allowsDiagonals: Bool
    private var travel = CGVector.zero
    public private(set) var direction: Direction?

    public init(allowsDiagonals: Bool) {
        self.allowsDiagonals = allowsDiagonals
    }

    /// Adds finger movement: `dx` grows to the right and `dy` grows upward.
    public mutating func add(dx: CGFloat, dy: CGFloat) {
        travel.dx += dx
        travel.dy += dy
        let length = hypot(travel.dx, travel.dy)
        if length > Self.reach {
            travel.dx *= Self.reach / length
            travel.dy *= Self.reach / length
        }
        guard length >= Self.threshold else {
            direction = nil
            return
        }

        let angle = atan2(travel.dy, travel.dx) * 180 / .pi
        if let direction, let sector = sectors.first(where: { $0.direction == direction }),
           Self.gap(angle, sector.angle) <= sector.halfWidth + Self.stickiness {
            return
        }
        direction = sectors.min { a, b in
            Self.gap(angle, a.angle) - a.halfWidth < Self.gap(angle, b.angle) - b.halfWidth
        }?.direction
    }

    private struct Sector {
        let direction: Direction
        let angle: CGFloat
        let halfWidth: CGFloat
    }

    /// Straight swipes get wider sectors than diagonals because they are used far more often.
    private var sectors: [Sector] {
        let straight: CGFloat = allowsDiagonals ? 27 : 45
        let cardinals = [
            Sector(direction: .right, angle: 0, halfWidth: straight),
            Sector(direction: .up, angle: 90, halfWidth: straight),
            Sector(direction: .left, angle: 180, halfWidth: straight),
            Sector(direction: .down, angle: -90, halfWidth: straight),
        ]
        guard allowsDiagonals else { return cardinals }
        return cardinals + [
            Sector(direction: .upRight, angle: 45, halfWidth: 18),
            Sector(direction: .upLeft, angle: 135, halfWidth: 18),
            Sector(direction: .downLeft, angle: -135, halfWidth: 18),
            Sector(direction: .downRight, angle: -45, halfWidth: 18),
        ]
    }

    private static func gap(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        let difference = abs(a - b).truncatingRemainder(dividingBy: 360)
        return min(difference, 360 - difference)
    }
}
