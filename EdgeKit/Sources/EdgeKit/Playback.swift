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

    /// Whether it's an iPhone, iPad or another Mac that plays over AirPlay on this one.
    public var isAirPlay: Bool { bundle == "com.apple.airplay.receiver" }

    func belongs(to bundle: String) -> Bool { self.bundle == bundle || app == bundle }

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
    /// Whether there is no picture, only something to hear.
    public var isSoundOnly: Bool
    /// Only known when it was asked for.
    public var song: Song?

    public init(
        player: MediaPlayer, duration: Double, elapsed: Double, rate: Double, reportedAt: Double,
        isSoundOnly: Bool = false, song: Song? = nil
    ) {
        self.player = player
        self.duration = duration
        self.elapsed = elapsed
        self.rate = rate
        self.reportedAt = reportedAt
        self.isSoundOnly = isSoundOnly
        self.song = song
    }

    /// Players report their position now and then, so the time since has to be added.
    public func position(at time: Double) -> Double {
        let current = elapsed + max(0, time - reportedAt) * rate
        return min(max(current, 0), duration)
    }

    /// Whether the end was reached, and something else plays by now.
    public func isOver(at time: Double) -> Bool {
        position(at: time) >= duration
    }

    /// Whether a slider stands where this is, so that it's the time bar and not the volume.
    ///
    /// - Parameters:
    ///   - range: What the slider goes from and to. Some count seconds, others go from 0 to 100.
    ///   - time: In seconds since 1970.
    public func isShown(by value: Double, in range: ClosedRange<Double>, at time: Double) -> Bool {
        guard duration > 0, range.lowerBound == 0, range.upperBound > 0 else { return false }
        // Neither of the two is always up to date.
        return abs(value / range.upperBound - position(at: time) / duration) <= max(0.02, 5 / duration)
    }

    /// - Parameter time: When it got there, in seconds since 1970.
    public func moved(to position: Double, at time: Double) -> Playback {
        var moved = self
        moved.elapsed = position
        moved.reportedAt = time
        return moved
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

    /// An iPhone that was paused goes on telling macOS that it plays over AirPlay, so listen instead.
    ///
    /// - Parameter audible: The processes that can be heard.
    public func corrected(audible: Set<Int32>) -> Playback {
        guard player.isAirPlay, rate > 0, !audible.contains(player.process) else { return self }
        var corrected = self
        corrected.rate = 0
        return corrected
    }

    /// Picks what a slide should move through, and what a tap should play or pause. Best first, because not all
    /// of them can be reached.
    ///
    /// macOS calls one player the active one. That can be a paused video whose window was merely clicked,
    /// while something else can be heard. So what plays in the app in front comes first, then anything else
    /// that plays. A paused player in front only comes before that when it is the active one, or when it was
    /// controlled last: whoever pauses a video wants the next tap to play it again.
    ///
    /// When nothing plays, it's the player someone looks at, and then the one that was used last.
    ///
    /// - Parameters:
    ///   - found: All known players, starting with the active one.
    ///   - front: The bundle identifier of the app in front.
    ///   - last: What was controlled last.
    ///   - uses: When each process was heard or controlled last.
    public static func order(
        _ found: [Playback], front: String?, last: MediaPlayer? = nil, uses: [Int32: Double] = [:]
    ) -> [Playback] {
        func isInFront(_ playback: Playback) -> Bool { front.map(playback.player.belongs) ?? false }
        let sorted = found.enumerated().sorted { one, other in
            let times = (uses[one.element.player.process] ?? 0, uses[other.element.player.process] ?? 0)
            return times.0 == times.1 ? one.offset < other.offset : times.0 > times.1
        }.map(\.element)
        let inFront = sorted.filter(isInFront)
        guard let playing = sorted.first(where: { $0.rate > 0 }) else {
            return inFront + sorted.filter { !isInFront($0) }
        }
        let active = found.first?.player
        // Nothing else may start while something plays.
        return [
            inFront.first { $0.rate > 0 }
                ?? inFront.first { $0.player == active || $0.player.process == last?.process }
                ?? playing
        ]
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
