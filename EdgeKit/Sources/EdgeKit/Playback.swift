import Foundation

/// A program that plays something, as macOS knows it.
public struct MediaPlayer: Sendable, Hashable, Codable {
    public var process: Int32
    /// Safari plays videos in a helper of its own, so this isn't always the app people see.
    public var bundle: String
    /// The app a helper plays for.
    public var app: String?

    /// Whether it's a website in Safari, or in another app that shows websites the way Safari does.
    public var isSafari: Bool { bundle.hasPrefix("com.apple.WebKit") }

    public func belongs(to bundle: String) -> Bool { self.bundle == bundle || app == bundle }

    public init(process: Int32, bundle: String, app: String? = nil) {
        self.process = process
        self.bundle = bundle
        self.app = app
    }
}

/// What is playing right now, as macOS last reported it.
public struct Playback: Sendable, Equatable, Codable {
    public var player: MediaPlayer
    /// 0 when there is no end, like in a live stream.
    public var duration: Double
    /// Position in seconds at `reportedAt`.
    public var elapsed: Double
    public var rate: Double
    /// Seconds since 1970.
    public var reportedAt: Double

    public init(player: MediaPlayer, duration: Double, elapsed: Double, rate: Double, reportedAt: Double) {
        self.player = player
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

    /// Players take seconds to report that they were moved. Until then, `last` is what the track really does.
    public func corrected(by last: Playback?) -> Playback {
        guard let last, last.player.process == player.process, last.duration == duration,
              last.reportedAt > reportedAt
        else { return self }
        var corrected = self
        corrected.elapsed = last.elapsed
        corrected.rate = last.rate
        corrected.reportedAt = last.reportedAt
        return corrected
    }

    /// Picks what a slide should move through.
    ///
    /// macOS calls one player the active one. That can be a paused video whose window was merely clicked,
    /// while something else can be heard. So it only comes first when its app is in front.
    ///
    /// - Parameters:
    ///   - found: All known players, starting with the active one.
    ///   - front: The bundle identifier of the app in front.
    public static func pick(from found: [Playback], front: String?) -> Playback? {
        guard let active = found.first, let front, !active.player.belongs(to: front) else { return found.first }
        return found.first { $0.rate > 0 } ?? found.first { $0.player.belongs(to: front) } ?? active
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

/// A seek that means a speed, for the browser extension. It says so with the fraction of the second.
public enum SpeedSignal {
    /// - Returns: A position close to the given one, so nothing much happens where the extension is missing.
    public static func position(near position: Double, speed: Int) -> Double {
        position.rounded(.down) + Double(speed) / 1000 + 0.00037
    }
}

/// Writes times the way video players do.
public enum Clock {
    /// Like 0:05, 12:34 or 1:02:03.
    public static func text(_ seconds: Double, locale: Locale = .current) -> String {
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(Int(seconds)).formatted(Duration.TimeFormatStyle(pattern: pattern, locale: locale))
    }

    /// How far a jump goes, like +1:20 or −0:15. Always fits the two times next to it.
    public static func change(from start: Double, to target: Double, locale: Locale = .current) -> String {
        let change = Int(target) - Int(start)
        return (change < 0 ? "−" : "+") + text(Double(abs(change)), locale: locale)
    }
}
