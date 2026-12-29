import CoreGraphics

/// A place a window can be sent to.
public enum WindowTarget: String, Sendable, CaseIterable {
    case fill, center
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird
    case leftTwoThirds, rightTwoThirds
}

/// Frames for window targets. Coordinates have their origin at the top left, as in Accessibility
/// and Core Graphics.
public enum WindowLayout {
    /// - Parameters:
    ///   - area: The part of the display that windows may use.
    ///   - margin: Space around and between tiled windows.
    ///   - current: The window's frame, whose size `center` keeps.
    public static func frame(
        for target: WindowTarget, in area: CGRect, margin: CGFloat, current: CGRect
    ) -> CGRect {
        func tile(column: Int, of columns: Int, spanning: Int = 1, row: Int = 0, ofRows rows: Int = 1) -> CGRect {
            let cell = CGSize(
                width: (area.width - margin * CGFloat(columns + 1)) / CGFloat(columns),
                height: (area.height - margin * CGFloat(rows + 1)) / CGFloat(rows)
            )
            return CGRect(
                x: area.minX + margin + CGFloat(column) * (cell.width + margin),
                y: area.minY + margin + CGFloat(row) * (cell.height + margin),
                width: cell.width * CGFloat(spanning) + margin * CGFloat(spanning - 1),
                height: cell.height
            ).integral
        }

        switch target {
        case .fill: return tile(column: 0, of: 1)
        case .leftHalf: return tile(column: 0, of: 2)
        case .rightHalf: return tile(column: 1, of: 2)
        case .topHalf: return tile(column: 0, of: 1, row: 0, ofRows: 2)
        case .bottomHalf: return tile(column: 0, of: 1, row: 1, ofRows: 2)
        case .topLeft: return tile(column: 0, of: 2, row: 0, ofRows: 2)
        case .topRight: return tile(column: 1, of: 2, row: 0, ofRows: 2)
        case .bottomLeft: return tile(column: 0, of: 2, row: 1, ofRows: 2)
        case .bottomRight: return tile(column: 1, of: 2, row: 1, ofRows: 2)
        case .leftThird: return tile(column: 0, of: 3)
        case .centerThird: return tile(column: 1, of: 3)
        case .rightThird: return tile(column: 2, of: 3)
        case .leftTwoThirds: return tile(column: 0, of: 3, spanning: 2)
        case .rightTwoThirds: return tile(column: 1, of: 3, spanning: 2)
        case .center:
            let size = CGSize(
                width: min(current.width, area.width - margin * 2),
                height: min(current.height, area.height - margin * 2)
            )
            return CGRect(
                x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                width: size.width, height: size.height
            ).integral
        }
    }

    /// The display to use for `target`. A window that already fills the left or right half moves on
    /// to the display next to it, and lands on the side it came from.
    public static func destination(
        for target: WindowTarget, current: CGRect, area: CGRect, others: [CGRect], margin: CGFloat
    ) -> (target: WindowTarget, area: CGRect) {
        guard target == .leftHalf || target == .rightHalf,
              isClose(current, frame(for: target, in: area, margin: margin, current: current))
        else { return (target, area) }

        let isLeft = target == .leftHalf
        let next = others
            .filter { isLeft ? $0.maxX <= area.minX + 1 : $0.minX >= area.maxX - 1 }
            .min { abs($0.midX - area.midX) < abs($1.midX - area.midX) }
        guard let next else { return (target, area) }
        return (isLeft ? .rightHalf : .leftHalf, next)
    }

    /// The closest place to `frame` where all of it is inside `area`. Too big a window sticks out at the
    /// right and the bottom.
    public static func fit(_ frame: CGRect, in area: CGRect) -> CGPoint {
        CGPoint(
            x: max(min(frame.minX, area.maxX - frame.width), area.minX),
            y: max(min(frame.minY, area.maxY - frame.height), area.minY)
        )
    }

    /// Where a window goes so that nothing of it is behind a strip at the top of a display. `nil` if it's fine
    /// where it is.
    ///
    /// It moves down when there is room for it. Otherwise only its top does, and the window gets lower.
    public static func frame(_ window: CGRect, clearing strip: CGRect, in area: CGRect) -> CGRect? {
        guard window.minX < strip.maxX, window.maxX > strip.minX, window.minY < strip.maxY, window.maxY > strip.maxY
        else { return nil }
        var moved = window
        moved.origin.y = strip.maxY.rounded(.up)
        // The upper half of the display has a neighbor below it.
        let isHalf = abs(window.height - area.height / 2) < 20
        if isHalf || moved.maxY > area.maxY { moved.size.height = max(window.maxY - moved.minY, 100) }
        return moved
    }

    /// Where a window goes when it gets its old size back in the middle of a drag. Its top stays where it
    /// is, and the pointer stays over the same part of the title bar.
    /// - Parameter grab: How far from its left side the window was grabbed.
    public static func frame(restoring size: CGSize, of dragged: CGRect, grabbedAt grab: CGFloat) -> CGRect {
        let share = min(max(grab / dragged.width, 0), 1)
        let x = dragged.minX + grab - share * size.width
        return CGRect(x: x.rounded(), y: dragged.minY, width: size.width, height: size.height)
    }

    /// Whether two frames match, allowing for apps that round their window size.
    public static func isClose(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 12) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.maxX - b.maxX) <= tolerance && abs(a.maxY - b.maxY) <= tolerance
    }
}
