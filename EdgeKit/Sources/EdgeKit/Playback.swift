import Foundation

/// What is playing right now, as macOS last reported it.
public struct Playback: Sendable, Equatable, Codable {
    public var duration: Double
    /// Position in seconds at `reportedAt`.
    public var elapsed: Double
    public var rate: Double
    /// Seconds since 1970.
    public var reportedAt: Double

    public init(duration: Double, elapsed: Double, rate: Double, reportedAt: Double) {
        self.duration = duration
        self.elapsed = elapsed
        self.rate = rate
        self.reportedAt = reportedAt
    }

    /// Players report their position now and then, so the time since has to be added.
    public func position(at time: Double) -> Double {
        let current = elapsed + max(0, time - reportedAt) * rate
        return min(max(current, 0), duration)
    }
}

/// Maps a slide along the media edge to a position in the track.
public struct Scrub: Sendable, Equatable {
    /// At 2× sensitivity one pad width covers the whole track, or this many seconds of a longer one.
    static let longestSpan = 600.0

    public let start: Double
    public let duration: Double

    public init(start: Double, duration: Double) {
        self.start = start
        self.duration = duration
    }

    /// `offset` is the distance slid, in pad widths.
    public func target(offset: Double, sensitivity: Double) -> Double {
        let span = min(duration, Self.longestSpan) * sensitivity / 2
        // Stopping just short of the end keeps the player from jumping to the next track.
        return min(max(start + offset * span, 0), max(duration - 1, 0))
    }
}
