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

    /// A slide along the media edge. The position it starts from arrives a moment after it began.
    private struct Seek {
        var scrub: Scrub?
        var offset = 0.0
        var isLifted = false
        var lastSent: TimeInterval = 0
    }

    private var seek: Seek?
    private var lastRefresh: TimeInterval = 0
    private var observedOutput: AudioObjectID?

    // MARK: - Commands

    /// Does nothing when nothing is playing. macOS would open Music otherwise.
    func send(_ command: MediaCommand) {
        Task {
            if !hasMedia { await refresh() }
            guard hasMedia else { return }
            let code: UInt32 = switch command {
            case .playPause: 2
            case .next: 4
            case .previous: 5
            }
            _ = Self.sendCommand?(code, nil)
        }
    }

    /// - Parameter onReady: Called once it's known what the slide moves through. Not called when there
    ///   is nothing, or when it can't be moved through, like a live stream.
    func beginSeeking(onReady: @escaping () -> Void) {
        seek = Seek()
        Task {
            let playback = await refresh()
            guard seek != nil else { return }
            guard let playback, playback.duration > 1 else {
                seek = nil
                return
            }
            seek?.scrub = Scrub(start: playback.position(at: Date().timeIntervalSince1970), duration: playback.duration)
            onReady()
            apply()
        }
    }

    /// - Parameter offset: Distance slid so far, in pad widths.
    func moveSeek(to offset: Double) {
        seek?.offset = offset
        apply()
    }

    func endSeeking() {
        seek?.isLifted = true
        apply()
    }

    private func apply() {
        guard let current = seek, let scrub = current.scrub else { return }
        let now = ProcessInfo.processInfo.systemUptime
        // Players can't keep up with every movement, but the last one has to count.
        if current.isLifted || now - current.lastSent >= 0.1, current.offset != 0 {
            Self.setElapsedTime?(scrub.target(offset: current.offset, sensitivity: sensitivity))
            seek?.lastSent = now
        }
        if current.isLifted { seek = nil }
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

    @discardableResult private func refresh() async -> Playback? {
        let playback = await Self.read()
        hasMedia = playback != nil
        return playback
    }

    /// macOS only tells its own programs what is playing. `osascript` is one of them, and takes about a
    /// tenth of a second to answer.
    @concurrent private static func read() async -> Playback? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", script]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = try? output.fileHandleForReading.readToEnd()
        return data.flatMap { try? JSONDecoder().decode(Playback.self, from: $0) }
    }

    private nonisolated static let script = """
        ObjC.import('Foundation');
        function run() {
            $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
            const item = $.NSClassFromString('MRNowPlayingRequest').localNowPlayingItem;
            if (item.isNil() || item.nowPlayingInfo.isNil()) return '';
            const value = (key) => {
                const value = item.nowPlayingInfo.valueForKey('kMRMediaRemoteNowPlayingInfo' + key);
                return value.isNil() ? null : value.js instanceof Date ? value.js.getTime() / 1000 : value.js;
            };
            return JSON.stringify({
                duration: value('Duration') ?? 0,
                elapsed: value('ElapsedTime') ?? 0,
                rate: value('PlaybackRate') ?? 0,
                reportedAt: value('Timestamp') ?? Date.now() / 1000,
            });
        }
        """

    private static let mediaRemote = PrivateFramework("MediaRemote")
    private static let sendCommand = mediaRemote.function(
        "MRMediaRemoteSendCommand", as: (@convention(c) (UInt32, CFDictionary?) -> Bool).self)
    private static let setElapsedTime = mediaRemote.function(
        "MRMediaRemoteSetElapsedTime", as: (@convention(c) (Double) -> Void).self)
}
