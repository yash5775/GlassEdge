import CoreGraphics

/// A window on screen. Coordinates have their origin at the top left.
public struct WindowInfo: Sendable, Equatable {
    public var id: Int
    public var owner: Int32
    public var frame: CGRect

    public init(id: Int, owner: Int32, frame: CGRect) {
        self.id = id
        self.owner = owner
        self.frame = frame
    }
}

/// The border two neighboring windows share.
public struct Divider: Sendable, Equatable {
    public enum Axis: Sendable { case vertical, horizontal }

    /// `vertical` when the windows sit side by side, `horizontal` when they are stacked.
    public let axis: Axis
    /// The window on the left, or on top.
    public let leading: WindowInfo
    /// The window on the right, or below.
    public let trailing: WindowInfo

    /// How far from the border the pointer may be. Matches the zone where macOS resizes windows.
    static let grab: CGFloat = 6
    static let widestGap: CGFloat = 24
    static let smallestWindow: CGFloat = 120

    var gap: CGFloat {
        axis == .vertical ? trailing.frame.minX - leading.frame.maxX : trailing.frame.minY - leading.frame.maxY
    }

    /// Finds the divider under `point`. `windows` must be ordered front to back.
    public static func find(at point: CGPoint, in windows: [WindowInfo]) -> Divider? {
        for axis in [Axis.vertical, .horizontal] {
            for leading in windows {
                for trailing in windows where trailing.id != leading.id {
                    let divider = Divider(axis: axis, leading: leading, trailing: trailing)
                    if divider.contains(point), divider.isVisible(at: point, in: windows) { return divider }
                }
            }
        }
        return nil
    }

    private func contains(_ point: CGPoint) -> Bool {
        guard gap >= -2, gap <= Self.widestGap else { return false }
        let a = leading.frame, b = trailing.frame
        switch axis {
        case .vertical:
            let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
            return overlap >= min(a.height, b.height) * 0.6
                && point.y > max(a.minY, b.minY) && point.y < min(a.maxY, b.maxY)
                && point.x >= a.maxX - Self.grab && point.x <= b.minX + Self.grab
        case .horizontal:
            let overlap = min(a.maxX, b.maxX) - max(a.minX, b.minX)
            return overlap >= min(a.width, b.width) * 0.6
                && point.x > max(a.minX, b.minX) && point.x < min(a.maxX, b.maxX)
                && point.y >= a.maxY - Self.grab && point.y <= b.minY + Self.grab
        }
    }

    /// Both windows have to be the frontmost ones right next to the pointer.
    private func isVisible(at point: CGPoint, in windows: [WindowInfo]) -> Bool {
        let inset = Self.grab + 2
        let before, after: CGPoint
        switch axis {
        case .vertical:
            before = CGPoint(x: leading.frame.maxX - inset, y: point.y)
            after = CGPoint(x: trailing.frame.minX + inset, y: point.y)
        case .horizontal:
            before = CGPoint(x: point.x, y: leading.frame.maxY - inset)
            after = CGPoint(x: point.x, y: trailing.frame.minY + inset)
        }
        return windows.first { $0.frame.contains(before) }?.id == leading.id
            && windows.first { $0.frame.contains(after) }?.id == trailing.id
    }

    /// Where the neighbor has to go now that one of the windows has the frame `resized`. Returns `nil`
    /// when the shared border didn't move, or when the window was moved rather than resized.
    public func neighborFrame(afterResizing id: Int, to resized: CGRect) -> CGRect? {
        let isLeading = id == leading.id
        let before = isLeading ? leading.frame : trailing.frame
        var neighbor = isLeading ? trailing.frame : leading.frame

        switch (axis, isLeading) {
        case (.vertical, true):
            guard abs(resized.minX - before.minX) <= 2, resized.maxX != before.maxX else { return nil }
            let edge = min(resized.maxX + gap, neighbor.maxX - Self.smallestWindow)
            neighbor.size.width = neighbor.maxX - edge
            neighbor.origin.x = edge
        case (.vertical, false):
            guard abs(resized.maxX - before.maxX) <= 2, resized.minX != before.minX else { return nil }
            neighbor.size.width = max(resized.minX - gap - neighbor.minX, Self.smallestWindow)
        case (.horizontal, true):
            guard abs(resized.minY - before.minY) <= 2, resized.maxY != before.maxY else { return nil }
            let edge = min(resized.maxY + gap, neighbor.maxY - Self.smallestWindow)
            neighbor.size.height = neighbor.maxY - edge
            neighbor.origin.y = edge
        case (.horizontal, false):
            guard abs(resized.maxY - before.maxY) <= 2, resized.minY != before.minY else { return nil }
            neighbor.size.height = max(resized.minY - gap - neighbor.minY, Self.smallestWindow)
        }
        return neighbor
    }
}
