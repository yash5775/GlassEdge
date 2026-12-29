import CoreGraphics
import EdgeKit
import Foundation
import os

/// The time bar of a player, moved the way VoiceOver does it.
///
/// While an iPhone is connected over AirPlay, macOS passes a jump to no other player. Almost all of them have a
/// time bar though, and it can be moved while they're in the background.
nonisolated struct TimeBar: Sendable {
    private static let log = Logger(subsystem: "app.glassedge.mac", category: "TimeBar")

    let player: MediaPlayer
    let duration: Double
    /// Where the player is, as far as is known.
    var position: Double
    private let slider: AXElement
    /// The slider's value at the end. It's 0 at the beginning.
    private let end: Double
    /// How far a website goes at a time, in seconds. An app goes anywhere.
    private let step: Double?

    /// - Parameters:
    ///   - known: The bar that was used last. It works on while its app hides it.
    ///   - wake: Called with where the window is when it shows no time bar. Many players hide it until the
    ///     pointer moves over them, and it can't be found then.
    @concurrent static func find(
        for playback: Playback, known: TimeBar?, wake: @MainActor @Sendable (CGRect) -> Void
    ) async -> TimeBar? {
        if playback.player.isSafari { return await findOnPage(for: playback) }
        guard playback.duration > 1 else { return nil }

        let app = AXElement.application(playback.player.process)
        for look in 1...4 {
            let windows = app.windows
            let bars = windows.flatMap(\.sliders).compactMap { TimeBar(slider: $0, playback: playback) }
            // The volume could stand at the same place, but it's always shorter.
            if let bar = bars.max(by: { $0.width < $1.width }) {
                log.notice("Found in \(playback.player.bundle, privacy: .public) after \(look) looks")
                return bar
            }
            if let known, known.player == playback.player, known.duration == playback.duration, known.slider.number != nil {
                log.notice("Used again in \(playback.player.bundle, privacy: .public)")
                return known
            }
            if look == 1, let area = windows.first?.frame { await wake(area) }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        log.notice("Not found in \(playback.player.bundle, privacy: .public)")
        return nil
    }

    /// - Returns: `nil` when this slider is for something else, like the volume.
    private init?(slider: AXElement, playback: Playback) {
        let now = Date().timeIntervalSince1970
        guard slider.isAdjustable, let range = slider.range, let value = slider.number,
              playback.isShown(by: value, in: range, at: now)
        else { return nil }
        self.init(
            player: playback.player, duration: playback.duration, position: playback.position(at: now), slider: slider,
            end: range.upperBound, step: nil
        )
    }

    private init(player: MediaPlayer, duration: Double, position: Double, slider: AXElement, end: Double, step: Double?) {
        self.player = player
        self.duration = duration
        self.position = position
        self.slider = slider
        self.end = end
        self.step = step
    }

    private var width: CGFloat { slider.frame?.width ?? 0 }

    /// Only YouTube, because every website has a time bar of its own.
    private static func findOnPage(for playback: Playback) async -> TimeBar? {
        guard let slider = await PageButton.find(["ytp-progress-bar"], among: \.stops, of: playback.player),
              let end = slider.range?.upperBound, end > 1
        else { return nil }
        let isKnown = playback.duration > 0
        // It could be another video than the one macOS knows about.
        guard !isKnown || abs(end - playback.duration) < 2 else { return nil }
        // YouTube lets the bar stand still while it's hidden, so macOS knows the time better.
        let position = isKnown ? playback.position(at: Date().timeIntervalSince1970) : slider.number ?? 0
        return TimeBar(
            player: playback.player, duration: isKnown ? playback.duration : end, position: position, slider: slider,
            end: end, step: 5
        )
    }

    /// - Returns: Whether the player did it.
    @concurrent mutating func move(to target: Double) async -> Bool {
        guard let step else {
            guard slider.set(number: target / duration * end) else { return false }
            position = target
            return true
        }
        let count = Int(((target - position) / step).rounded())
        for _ in 0..<abs(count) {
            // Safari can answer too late although it did it.
            _ = count > 0 ? slider.increment() : slider.decrement()
        }
        guard slider.number != nil else { return false }
        position += Double(count) * step
        return true
    }
}
