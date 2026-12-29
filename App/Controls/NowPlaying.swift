import AppKit
import CoreAudio
import EdgeKit
import Foundation

/// Controls whatever app is playing something.
final class NowPlaying {
    /// Whether there is anything to control, as far as is known.
    private(set) var hasMedia = false {
        didSet { if hasMedia != oldValue { onAvailabilityChange?() } }
    }

    var onAvailabilityChange: (() -> Void)?
    /// Called whenever sound starts or stops, or comes from another place.
    var onSoundChange: (() -> Void)?
    /// Called with where a player was taken to, long before the player says so itself. `nil` when it refused.
    var onLanding: ((Playback?) -> Void)?
    /// Called with where a player is on the screen when its time bar is needed, but hidden.
    var onHiddenControls: ((CGRect) -> Void)?
    /// How far one pad width reaches.
    var sensitivity = 2.0

    /// A slide along the media edge, from the first movement until the player is where it should be.
    private final class Slide {
        /// Where the track was, once that is known.
        var scrub: Scrub?
        /// Distance slid so far, in pad widths.
        var offset = 0.0
        var isLifted = false
    }

    private let display = SeekDisplay()
    private let history = AudioHistory()
    private var slide: Slide?
    private var following: Task<Void, Never>?
    private var sending: Task<Void, Never>?
    /// What was controlled last.
    private var player: MediaPlayer?
    /// The time bar that was moved last.
    private var bar: TimeBar?
    /// Where the last slide or jump went to.
    private var landing: Playback? {
        didSet { onLanding?(landing) }
    }
    private var lastRefresh: TimeInterval = 0
    private var observedOutput: AudioObjectID?

    // MARK: - Commands

    /// Does nothing when nothing is playing. macOS would open Music otherwise.
    func send(_ command: MediaCommand) {
        let previous = sending
        sending = Task {
            await previous?.value
            let found = await refresh()
            let active = found.first?.player
            let uses = history.times
            let latest = found.map(\.player).filter { uses[$0.process] != nil }.max { uses[$0.process]! < uses[$1.process]! }
            for target in order(found + unknownVideos(besides: found)) {
                let isLatest = target.player == latest
                if await press(command, on: target, isActive: target.player == active, isLatest: isLatest) {
                    player = target.player
                    history.add(target.player)
                    return
                }
                // This one was meant, so nothing else may start instead. Others may be long forgotten, like a
                // video in a tab behind the page someone reads.
                guard let active, target.rate > 0 || isLatest else { continue }
                if target.player.isSafari {
                    display.explainHiddenVideo(in: target.player)
                } else {
                    display.explain(that: active, keepsControlsFrom: target.player, isPlaying: target.rate > 0)
                }
                display.hide()
                return
            }
            if active != nil { MediaRemote.send(command.code) }
        }
    }

    /// - Parameters:
    ///   - isActive: Whether macOS passes commands to it.
    ///   - isLatest: Whether it was used last.
    /// - Returns: Whether it was the right one, and could be reached.
    private func press(_ command: MediaCommand, on target: Playback, isActive: Bool, isLatest: Bool) async -> Bool {
        let player = target.player
        if player.isSafari {
            // Websites seldom tell macOS how to get to the next video, but most have a button for it. And macOS
            // may know a video in another tab, while someone wants to play the one they see.
            let isSeen = target.rate == 0 && player.app == front?.bundleIdentifier
            if !isActive || command != .playPause || isSeen, await PageButton.press(command, of: player) { return true }
            // Only the app is in front then. Its video is in a tab that can't be seen.
            if isSeen, !isLatest { return false }
        } else if !isActive, !player.isAirPlay, await MenuButton.press(command, of: player) {
            return true
        }
        guard isActive else { return false }
        MediaRemote.send(command.code)
        return true
    }

    /// macOS forgets a video in Safari when it hasn't played for a while, and doesn't know one that never did.
    private func unknownVideos(besides found: [Playback]) -> [Playback] {
        var players = history.players.filter { $0.isSafari && $0.app.map(PageButton.isSafari) == true }
        if let page = front.flatMap(PageButton.inPage) { players.append(page) }
        var apps = Set(found.filter(\.player.isSafari).map(\.player.app))
        return players.filter { apps.insert($0.app).inserted }.map {
            Playback(player: $0, duration: 0, elapsed: 0, rate: 0, reportedAt: 0)
        }
    }

    /// - Parameter onReady: Called once it's known what the slide moves through. Not called when there
    ///   is nothing, or when it can't be moved through, like a live stream.
    func beginSeeking(onReady: @escaping () -> Void) {
        let slide = Slide()
        self.slide = slide
        let previous = following
        following = Task {
            await previous?.value
            defer { if self.slide === slide { display.hide() } }
            guard let (playback, bar) = await seekable(in: await refresh()) else { return }
            player = playback.player
            slide.scrub = Scrub(start: playback.position(at: Date().timeIntervalSince1970), duration: playback.duration)
            onReady()
            show(slide)
            await follow(slide, through: playback, with: bar)
        }
    }

    /// - Returns: What a slide moves through, and its time bar when macOS passes jumps to another player.
    private func seekable(in found: [Playback]) async -> (Playback, TimeBar?)? {
        let active = found.first?.player
        for target in order(found + unknownVideos(besides: found)) {
            var target = target.corrected(by: landing)
            if target.player == active { return target.duration > 1 ? (target, nil) : nil }

            if var bar = await TimeBar.find(for: target, known: bar, wake: { [weak self] in self?.onHiddenControls?($0) }) {
                let now = Date().timeIntervalSince1970
                if target.duration == 0 {
                    // macOS doesn't know this video, but its time bar does. It lags behind after a slide though.
                    target.duration = bar.duration
                    target = target.moved(to: bar.position, at: now - 60).corrected(by: landing)
                }
                bar.position = target.position(at: now)
                return (target, bar)
            }
            // This one was meant, so nothing else may move instead.
            guard let active, found.contains(where: { $0.player == target.player }) else { continue }
            if target.duration > 1 {
                display.explain(that: active, keepsControlsFrom: target.player, isPlaying: target.rate > 0)
            }
            return nil
        }
        return nil
    }

    /// - Parameter offset: Distance slid so far, in pad widths.
    func moveSeek(to offset: Double) {
        guard let slide else { return }
        slide.offset = offset
        show(slide)
    }

    func endSeeking() {
        slide?.isLifted = true
    }

    private func show(_ slide: Slide) {
        guard let scrub = slide.scrub, let player else { return }
        display.show(scrub, target: scrub.target(offset: slide.offset, sensitivity: sensitivity), in: player)
    }

    /// Takes the player to where the finger is, until the finger is lifted and the player has arrived.
    ///
    /// - Parameter bar: What to do it with, when macOS doesn't pass jumps to this player.
    private func follow(_ slide: Slide, through playback: Playback, with bar: TimeBar?) async {
        guard let scrub = slide.scrub else { return }
        var bar = bar
        if playback.isSoundOnly {
            // There is no picture to look at, and music is silent for a third of a second after every jump. So
            // it plays on, and jumps once.
            while !slide.isLifted { try? await Task.sleep(nanoseconds: 20_000_000) }
            // The next song shouldn't start in the middle.
            guard !playback.isOver(at: Date().timeIntervalSince1970) else { return }
        }
        let start = scrub.target(offset: 0, sensitivity: sensitivity)
        var arrived = start
        var isUnlocked = bar != nil || !playback.player.isSafari
        var isPaused = false
        var refusals = 0

        while true {
            let isLast = slide.isLifted
            let target = scrub.target(offset: slide.offset, sensitivity: sensitivity)
            if target != arrived {
                let isThere = if let isMoved = await bar?.move(to: target) {
                    isMoved
                } else {
                    await MediaRemote.send(.seek, to: playback.player, position: target)
                }
                if isThere {
                    arrived = target
                    refusals = 0
                } else if !isUnlocked {
                    isUnlocked = true
                    isPaused = playback.rate > 0
                    await unlock(playback)
                } else {
                    refusals += 1
                }
            }
            if isLast, arrived == target { break }
            if refusals > 12 {
                slide.scrub = nil
                break
            }
            // Players can't keep up with every movement.
            try? await Task.sleep(nanoseconds: 100_000_000)
        }

        if isPaused { await MediaRemote.send(.play, to: playback.player) }
        if arrived != start {
            landing = playback.moved(to: bar?.position ?? arrived, at: Date().timeIntervalSince1970)
        }
        if let bar { self.bar = bar }
    }

    /// Takes the active player to another time.
    func jump(to position: Double, in playback: Playback) {
        let previous = following
        following = Task {
            await previous?.value
            var isThere = await MediaRemote.send(.seek, to: playback.player, position: position)
            if !isThere, playback.player.isSafari {
                await unlock(playback)
                for _ in 0..<12 where !isThere {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    isThere = await MediaRemote.send(.seek, to: playback.player, position: position)
                }
                if playback.rate > 0 { await MediaRemote.send(.play, to: playback.player) }
            }
            landing = isThere ? playback.moved(to: position, at: Date().timeIntervalSince1970) : nil
        }
    }

    /// Safari often refuses to move a YouTube video, but never one that was paused with a command. It takes up
    /// to half a second until that helps.
    private func unlock(_ playback: Playback) async {
        if playback.rate == 0 {
            // A video that is paused already has to play for a moment before it can be paused.
            await MediaRemote.send(.play, to: playback.player)
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        await MediaRemote.send(.pause, to: playback.player)
    }

    // MARK: - What is playing

    /// Looks again whenever sound starts or stops, which costs nothing in between.
    func observe() {
        history.start()
        AudioObjectID(kAudioObjectSystemObject).observe(kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in
            self?.observeOutput()
        }
        observeOutput()
    }

    private func observeOutput() {
        soundChanged()
        guard let output = AudioDevice.output?.id, output != observedOutput else { return }
        observedOutput = output
        output.observe(kAudioDevicePropertyDeviceIsRunningSomewhere) { [weak self] in
            if self?.observedOutput == output { self?.soundChanged() }
        }
    }

    private func soundChanged() {
        onSoundChange?()
        // Every alert sound starts and stops the speakers too.
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastRefresh > 5 else { return }
        lastRefresh = now
        Task {
            // Players tell macOS what they play a moment after the sound starts.
            try? await Task.sleep(nanoseconds: 700_000_000)
            await refresh()
        }
    }

    /// - Returns: All players that matter, starting with the one macOS calls active.
    @discardableResult private func refresh() async -> [Playback] {
        let known = AudioSource.players
        var others = known.map(\.player) + history.players.prefix(5)
        if let player { others.append(player) }
        // A film that was opened and never played isn't known from its sound.
        if let front, let bundle = front.bundleIdentifier {
            others.append(MediaPlayer(process: front.processIdentifier, bundle: bundle))
        }
        var processes: Set<pid_t> = []
        let found = await MediaRemote.read(others: others.filter { processes.insert($0.process).inserted })
        hasMedia = !found.isEmpty
        guard AudioSource.isKnown else { return found }
        let audible = Set(known.filter(\.isAudible).map(\.process))
        return found.map { $0.corrected(audible: audible) }
    }

    private var front: NSRunningApplication? { NSWorkspace.shared.frontmostApplication }

    private func order(_ found: [Playback]) -> [Playback] {
        Playback.order(found, front: front?.bundleIdentifier, last: player, uses: history.times)
    }
}

private extension MediaCommand {
    var code: MediaRemote.Command {
        switch self {
        case .playPause: .playPause
        case .next: .next
        case .previous: .previous
        }
    }
}
