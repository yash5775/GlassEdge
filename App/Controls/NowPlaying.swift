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
    private var slide: Slide?
    private var following: Task<Void, Never>?
    private var sending: Task<Void, Never>?
    /// What was controlled last.
    private var player: MediaPlayer?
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
            guard let active = found.first?.player, let target = pick(from: found) else { return }
            player = target.player
            let isActive = target.player == active
            // Websites seldom tell macOS how to get to the next video, but most have a button for it.
            if target.player.isSafari, !isActive || command != .playPause,
               await PageButton.press(command, of: target.player) { return }
            guard isActive else {
                display.explain(that: active, keepsControlsFrom: target.player, isPlaying: target.rate > 0)
                display.hide()
                return
            }
            let code: MediaRemote.Command = switch command {
            case .playPause: .playPause
            case .next: .next
            case .previous: .previous
            }
            MediaRemote.send(code)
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
            let found = await refresh()
            guard let playback = pick(from: found)?.corrected(by: landing),
                  playback.duration > 1
            else { return }
            player = playback.player
            if let active = found.first?.player, active != playback.player {
                display.explain(that: active, keepsControlsFrom: playback.player, isPlaying: playback.rate > 0)
                return
            }
            slide.scrub = Scrub(start: playback.position(at: Date().timeIntervalSince1970), duration: playback.duration)
            onReady()
            show(slide)
            await follow(slide, through: playback)
        }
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
    private func follow(_ slide: Slide, through playback: Playback) async {
        guard let scrub = slide.scrub else { return }
        if playback.isSoundOnly {
            // There is no picture to look at, and music is silent for a third of a second after every jump. So
            // it plays on, and jumps once.
            while !slide.isLifted { try? await Task.sleep(nanoseconds: 20_000_000) }
            // The next song shouldn't start in the middle.
            guard !playback.isOver(at: Date().timeIntervalSince1970) else { return }
        }
        let start = scrub.target(offset: 0, sensitivity: sensitivity)
        var arrived = start
        var isUnlocked = !playback.player.isSafari
        var isPaused = false
        var refusals = 0

        while true {
            let isLast = slide.isLifted
            let target = scrub.target(offset: slide.offset, sensitivity: sensitivity)
            if target != arrived {
                if await MediaRemote.send(.seek, to: playback.player, position: target) {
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
        if arrived != start { landing = playback.moved(to: arrived, at: Date().timeIntervalSince1970) }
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
        observeSystem(kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in self?.observeOutput() }
        observeOutput()
    }

    private func observeOutput() {
        soundChanged()
        guard let output = AudioDevice.output?.id, output != observedOutput else { return }
        observedOutput = output
        observe(output, kAudioDevicePropertyDeviceIsRunningSomewhere) { [weak self] in
            if self?.observedOutput == output { self?.soundChanged() }
        }
    }

    private func observeSystem(_ selector: AudioObjectPropertySelector, _ action: @escaping () -> Void) {
        observe(AudioObjectID(kAudioObjectSystemObject), selector, action)
    }

    private func observe(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ action: @escaping () -> Void) {
        var address = AudioObjectPropertyAddress(selector)
        AudioObjectAddPropertyListenerBlock(object, &address, .main) { _, _ in MainActor.assumeIsolated(action) }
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
        var others = known.map { MediaPlayer(process: $0.process, bundle: $0.bundle) }
        if let player { others.append(player) }
        let found = await MediaRemote.read(others: others)
        hasMedia = !found.isEmpty
        guard AudioSource.isKnown else { return found }
        let audible = Set(known.filter(\.isAudible).map(\.process))
        return found.map { $0.corrected(audible: audible) }
    }

    private func pick(from found: [Playback]) -> Playback? {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        return Playback.pick(from: found, front: front, last: player)
    }
}
