import Foundation

/// One finger on the surface. `x` runs left to right and `y` bottom to top, both 0…1.
public struct Touch: Sendable, Equatable {
    public var id: Int
    public var x: Double
    public var y: Double
    /// Contact size in millimetres. Large contacts are palms.
    public var diameter: Double

    public init(id: Int, x: Double, y: Double, diameter: Double = 8) {
        self.id = id
        self.x = x
        self.y = y
        self.diameter = diameter
    }
}

/// Every finger that is down at one moment.
public struct TouchFrame: Sendable, Equatable {
    public var time: TimeInterval
    public var touches: [Touch]

    public init(time: TimeInterval, touches: [Touch]) {
        self.time = time
        self.touches = touches
    }
}

/// The physical surface of a trackpad or Magic Mouse, in millimetres.
public struct Pad: Sendable, Equatable {
    public enum Kind: Sendable { case trackpad, mouse }

    public var kind: Kind
    public var width: Double
    public var height: Double

    public init(kind: Kind, width: Double, height: Double) {
        self.kind = kind
        self.width = width
        self.height = height
    }
}

public enum Edge: String, Sendable, CaseIterable {
    case left, right, top, bottom
}

public enum Corner: String, Sendable, CaseIterable, Codable {
    case topLeft, topRight, bottomLeft, bottomRight
}

/// What a slide along an edge changes.
public enum EdgeControl: String, Sendable, CaseIterable {
    case volume, brightness, keyLight, media
}

public enum StepDirection: Sendable, Equatable {
    case up, down
}

public enum MediaCommand: Sendable, Equatable {
    case previous, playPause, next
}

/// Modifier keys the engine cares about.
public struct HeldKeys: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let function = HeldKeys(rawValue: 1 << 0)
    public static let option = HeldKeys(rawValue: 1 << 1)
    public static let shift = HeldKeys(rawValue: 1 << 2)
}
