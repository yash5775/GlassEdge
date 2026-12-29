import CoreAudio
import EdgeKit
import Foundation

/// Remembers what was listened to last, however it was started: with a tap, on the page, or on the iPhone.
/// Nothing runs while nothing changes.
final class AudioHistory {
    private struct Use {
        var player: MediaPlayer
        var time: Double
    }

    /// When something was heard or controlled last, by process.
    private var uses: [pid_t: Use] = [:]
    /// What can be heard now, and since when.
    private var audible: [pid_t: Use] = [:]
    private var observed: Set<AudioObjectID> = []

    /// Nobody listens to a website that just goes ping.
    private static let shortest = 2.0

    /// Needs macOS 14.2. Before that, only what was controlled with a tap is remembered.
    func start() {
        guard #available(macOS 14.2, *) else { return }
        AudioObjectID(kAudioObjectSystemObject).observe(kAudioHardwarePropertyProcessObjectList) { [weak self] in
            self?.observePrograms()
        }
        observePrograms()
    }

    func add(_ player: MediaPlayer) {
        uses[player.process] = Use(player: player, time: now)
    }

    /// When each player was used last.
    var times: [Int32: Double] {
        let heard = audible.filter { now - $0.value.time >= Self.shortest }
        return uses.mapValues(\.time).merging(heard.mapValues { _ in now }) { $1 }
    }

    /// The ones that still run, starting with the last.
    var players: [MediaPlayer] {
        uses = uses.filter { kill($0.key, 0) == 0 || errno == EPERM }
        return uses.values.sorted { $0.time > $1.time }.map(\.player)
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    @available(macOS 14.2, *)
    private func observePrograms() {
        let objects = Set(AudioSource.objects)
        for object in objects.subtracting(observed) {
            object.observe(kAudioProcessPropertyIsRunning) { [weak self] in self?.update() }
        }
        observed = objects
        update()
    }

    private func update() {
        let playing = AudioSource.players.filter(\.isAudible)
        for app in playing where audible[app.process] == nil {
            audible[app.process] = Use(player: app.player, time: now)
        }
        for (process, use) in audible where !playing.contains(where: { $0.process == process }) {
            audible[process] = nil
            if now - use.time >= Self.shortest { add(use.player) }
        }
    }
}
