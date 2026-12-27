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
    /// What the last slide moved through.
    private var player: MediaPlayer?
    /// Where the last slide went to.
    private var landing: Playback?
    private var lastRefresh: TimeInterval = 0
    private var observedOutput: AudioObjectID?

    // MARK: - Commands

    /// Does nothing when nothing is playing. macOS would open Music otherwise.
    func send(_ command: MediaCommand) {
        Task {
            if !hasMedia { await refresh() }
            guard hasMedia else { return }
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
            guard let playback = await controllable(), playback.duration > 1 else { return }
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
        let start = scrub.target(offset: 0, sensitivity: sensitivity)
        var arrived = start
        var isUnlocked = !playback.player.isSafari
        var isPaused = false
        var refusals = 0

        while true {
            let isLast = slide.isLifted
            let target = scrub.target(offset: slide.offset, sensitivity: sensitivity)
            if target != arrived {
                // A finer position could look like a speed to the extension for YouTube.
                let position = (target * 10).rounded() / 10
                if await MediaRemote.send(.seek, to: playback.player, value: position) {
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
            landing = playback
            landing?.elapsed = arrived
            landing?.reportedAt = Date().timeIntervalSince1970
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

    // MARK: - Speed

    /// Plays faster, or at normal speed again when it already plays that fast.
    func toggleSpeed(_ speed: Int) {
        let previous = following
        following = Task {
            await previous?.value
            defer { display.hide() }
            guard let playback = await controllable() else { return }
            if playback.player.isBrowser {
                guard await signal(speed, to: playback) else {
                    display.explainMissingSpeed(in: playback.player, isBusy: true)
                    return
                }
            } else {
                await MediaRemote.send(.speed, to: playback.player, value: playback.rate == Double(speed) ? 1 : Double(speed))
            }
            // Paused videos report no speed.
            guard playback.rate > 0 else { return }
            for _ in 0..<5 {
                try? await Task.sleep(nanoseconds: 100_000_000)
                let rate = await refresh().first { $0.player == playback.player }?.rate ?? 0
                if rate > 0, rate != playback.rate { return display.show(speed: rate, in: playback.player) }
            }
            display.explainMissingSpeed(in: playback.player)
        }
    }

    /// Browsers have no command for the speed. The extension for YouTube reads it from a seek instead, and
    /// without the extension the video stays where it is.
    ///
    /// - Returns: Whether the page got it. Safari refuses while a video loads, for example.
    private func signal(_ speed: Int, to playback: Playback) async -> Bool {
        let position = SpeedSignal.position(near: playback.position(at: Date().timeIntervalSince1970), speed: speed)
        if await MediaRemote.send(.seek, to: playback.player, value: position) { return true }
        guard playback.player.isSafari else { return false }
        await unlock(playback)
        var isDone = false
        for _ in 0..<12 {
            isDone = await MediaRemote.send(.seek, to: playback.player, value: position)
            if isDone { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        if playback.rate > 0 { await MediaRemote.send(.play, to: playback.player) }
        return isDone
    }

    // MARK: - What is playing

    /// What gestures control right now. When that is out of reach, this says why.
    private func controllable() async -> Playback? {
        let found = await refresh()
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard let playback = Playback.pick(from: found, front: front)?.corrected(by: landing) else { return nil }
        player = playback.player
        if let active = found.first?.player, active != playback.player {
            display.explain(that: active, keepsControlsFrom: playback.player, isPlaying: playback.rate > 0)
            return nil
        }
        return playback
    }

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
        var others = AudioSource.audible.map { MediaPlayer(process: $0.process, bundle: $0.bundle) }
        if let player { others.append(player) }
        let found = await MediaRemote.read(others: others)
        hasMedia = !found.isEmpty
        return found
    }
}
