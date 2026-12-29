import AppKit
import EdgeKit

/// Follows the song that can be heard, finds its words, and shows them.
final class LiveLyrics {
    struct Options: Equatable {
        var isEnabled = false
        var size = IslandLook.Size.twoLines
        var colors = IslandLook.Colors.soft
        var isOnEveryDisplay = false
        var makesRoom = true
    }

    /// Called when a line was clicked, with the time in the song where it starts.
    var onJump: ((Double, Playback) -> Void)?

    /// Called with the places that windows should stay away from.
    var onRoom: (([WindowRoom.Strip]) -> Void)? {
        get { island.onRoom }
        set { island.onRoom = newValue }
    }

    /// Where the player was taken to. It says so itself only seconds later.
    var landing: Playback? {
        didSet { if landing != oldValue { update() } }
    }

    private struct Track: Equatable {
        var song: Song
        var player: MediaPlayer
        /// In whole seconds, because some players change their mind about the rest.
        var duration: Double
    }

    private var options = Options()
    private let island = Island()
    private let finder = LyricsFinder()

    /// Runs for as long as there is any sound.
    private var following: Task<Void, Never>?
    private var stopping: Task<Void, Never>?
    /// What macOS last said, starting with the player it calls active.
    private var found: [Playback] = []
    private var track: Track?
    private var loading: Task<Void, Never>?
    private var hiding: Task<Void, Never>?

    /// How long the song is kept after the music has stopped, in case it goes on.
    private static let patience = 8.0

    init() {
        island.onSeek = { [weak self] in self?.jump(to: $0) }
    }

    func apply(_ options: Options) {
        guard options != self.options else { return }
        self.options = options
        island.isOnEveryDisplay = options.isOnEveryDisplay
        island.makesRoom = options.makesRoom
        island.scene?.size = options.size
        island.scene?.colors = options.colors
        if options.isEnabled {
            soundChanged()
        } else {
            stop()
            island.isTucked = false
        }
    }

    /// Call this when sound starts or stops. Nothing runs while it's quiet.
    func soundChanged() {
        guard options.isEnabled else { return }
        stopping?.cancel()
        if AudioDevice.output?.isRunning == true {
            if following == nil { following = Task { await follow() } }
        } else if following != nil {
            stopping = Task {
                try? await Task.sleep(for: .seconds(Self.patience))
                if !Task.isCancelled { stop() }
            }
        }
    }

    private func stop() {
        [following, stopping, loading, hiding].forEach { $0?.cancel() }
        following = nil
        found = []
        track = nil
        island.scene = nil
    }

    // MARK: - Following

    private func follow() async {
        while !Task.isCancelled {
            let players = Self.others
            let reading = Task {
                while !Task.isCancelled {
                    await MediaRemote.follow(others: players) { [weak self] found in
                        guard !Task.isCancelled else { return }
                        self?.found = found
                        self?.update()
                    }
                    // It only ends by itself when something went wrong.
                    try? await Task.sleep(for: .seconds(5))
                }
            }
            defer { reading.cancel() }
            // An iPhone doesn't tell that it was paused, it can only be heard. New players have to be noticed too.
            while !Task.isCancelled, Self.others == players {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { update() }
            }
        }
    }

    private static var others: [MediaPlayer] {
        AudioSource.players.map { MediaPlayer(process: $0.process, bundle: $0.bundle) }
    }

    private func update() {
        let audible = Set(AudioSource.players.filter(\.isAudible).map(\.process))
        let playing = found.map { $0.corrected(by: landing) }.filter { playback in
            let isPaused = AudioSource.isKnown && playback.corrected(audible: audible).rate == 0
            return playback.rate > 0 && !isPaused && playback.song?.title.isEmpty == false
        }
        guard let playback = playing.first(where: { audible.contains($0.player.process) }) ?? playing.first,
              let song = playback.song
        else { return pause() }

        hiding?.cancel()
        hiding = nil
        let track = Track(song: song, player: playback.player, duration: playback.duration.rounded())
        if track != self.track { load(track) }
        move(to: playback)
    }

    /// The words go at once. All of them stay for a while when they were opened.
    private func pause() {
        guard let scene = island.scene, hiding == nil else { return }
        if scene.clock.rate > 0 { island.scene?.clock = SongClock(position: scene.clock.now, rate: 0) }
        hiding = Task {
            try? await Task.sleep(for: .seconds(Self.patience))
            guard !Task.isCancelled else { return }
            loading?.cancel()
            track = nil
            island.scene = nil
        }
    }

    /// Players report the same position again and again, a few hundredths apart. The light would stumble.
    private func move(to playback: Playback) {
        guard let clock = island.scene?.clock else { return }
        let position = playback.position(at: Date().timeIntervalSince1970)
        guard clock.rate != playback.rate || abs(clock.now - position) > 0.12 else { return }
        island.scene?.clock = SongClock(position: position, rate: playback.rate)
    }

    // MARK: - A new song

    /// These play no songs, so nobody has to know what someone listens to in them.
    private static let spoken: Set = ["com.apple.podcasts", "com.apple.iBooksX", "com.apple.TV"]

    private func load(_ track: Track) {
        self.track = track
        loading?.cancel()
        let songs = Self.spoken.contains(track.player.bundle) ? [] : LyricsSearch.songs(
            for: track.song, duration: track.duration, isWebsite: Self.isWebsite(track.player)
        )
        guard let first = songs.first else {
            island.scene = nil
            return
        }
        // Videos have more in their title than the name of the song.
        let name = first.artist.isEmpty ? track.song : first
        island.scene = LyricsScene(song: name, size: options.size, colors: options.colors)

        loading = Task {
            // Someone may be skipping through songs, and players tell about a new one piece by piece.
            try? await Task.sleep(for: .seconds(0.4))
            guard !Task.isCancelled else { return }
            async let picture: Void = showCover(of: track.player)
            let lyrics = await finder.lyrics(for: songs, duration: track.duration)
            if !Task.isCancelled { island.scene?.lyrics = lyrics }
            await picture
        }
    }

    private func showCover(of player: MediaPlayer) async {
        guard let cover = await cover(of: player), !Task.isCancelled else { return }
        island.scene?.cover = cover
    }

    /// The cover, or the icon of the app when there is none.
    private func cover(of player: MediaPlayer) async -> Cover? {
        for wait in [0, 1.5, 3] {
            // Websites load it after the song has started.
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return nil }
            if let data = await MediaRemote.cover(of: player), let cover = await Cover.make(from: data) { return cover }
        }
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: player.app ?? player.bundle).first
        guard let icon = app?.icon?.tiffRepresentation else { return nil }
        return await Cover.make(from: icon)
    }

    /// Whether the title can be anything, because it's what a website says.
    private static func isWebsite(_ player: MediaPlayer) -> Bool {
        if player.isSafari { return true }
        let browsers = NSWorkspace.shared.urlsForApplications(toOpen: URL(string: "https://lrclib.net")!)
            .compactMap { Bundle(url: $0)?.bundleIdentifier }
        // Websites that were made into apps have the name of the browser first.
        return browsers.contains { player.bundle.hasPrefix($0) || player.app?.hasPrefix($0) == true }
    }

    // MARK: - Jumping

    /// macOS only lets the active player be controlled, which is the first one.
    private func jump(to position: Double) {
        guard let playback = found.first, playback.player == track?.player else { return }
        landing = playback.moved(to: position, at: Date().timeIntervalSince1970)
        onJump?(position, playback)
    }
}
