import EdgeKit
import Foundation

/// The part of macOS that knows what every app plays, and passes commands on to them.
enum MediaRemote {
    enum Command: UInt32 {
        case play = 0
        case pause = 1
        case playPause = 2
        case next = 4
        case previous = 5
        case speed = 19
        case seek = 24
    }

    // MARK: - Commands

    /// Tells the player that macOS calls active. It's the only one that apps may control.
    static func send(_ command: Command) {
        _ = sendCommand?(command.rawValue, nil)
    }

    /// Does the same, and waits for the answer.
    ///
    /// - Parameters:
    ///   - player: The active player. macOS ignores any other one here and tells the active one.
    ///   - value: The position in seconds for `seek`, or how many times faster for `speed`.
    /// - Returns: Whether the player did it. Only a clear no counts as one, because not every player answers.
    @discardableResult
    static func send(_ command: Command, to player: MediaPlayer, value: Double? = nil) async -> Bool {
        guard let sendToClient, let client = createClient?(player.process, player.bundle as CFString)?.takeRetainedValue()
        else {
            if command == .seek, let value { setElapsedTime?(value) } else { send(command) }
            return true
        }
        let option = command == .speed ? "kMRMediaRemoteOptionPlaybackRate" : "kMRMediaRemoteOptionPlaybackPosition"
        let options = value.map { [option: $0] as CFDictionary }
        return await withCheckedContinuation { continuation in
            var waiting: CheckedContinuation<Bool, Never>? = continuation
            let finish = { (isDone: Bool) in
                waiting?.resume(returning: isDone)
                waiting = nil
            }
            _ = sendToClient(command.rawValue, options, nil, client, 0, .main) { _, answers in
                let answer = (answers as? [NSNumber])?.first?.intValue ?? 0
                finish(answer == 0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { finish(true) }
        }
    }

    private static let framework = PrivateFramework("MediaRemote")

    private typealias Answer = @convention(block) (UInt32, CFArray?) -> Void
    private static let sendToClient = framework.function(
        "MRMediaRemoteSendCommandToClient",
        as: (@convention(c) (UInt32, CFDictionary?, AnyObject?, AnyObject, UInt32, DispatchQueue, @escaping Answer) -> Bool).self)
    private static let createClient = framework.function(
        "MRNowPlayingClientCreate", as: (@convention(c) (Int32, CFString) -> Unmanaged<AnyObject>?).self)
    private static let sendCommand = framework.function(
        "MRMediaRemoteSendCommand", as: (@convention(c) (UInt32, CFDictionary?) -> Bool).self)
    private static let setElapsedTime = framework.function(
        "MRMediaRemoteSetElapsedTime", as: (@convention(c) (Double) -> Void).self)

    // MARK: - What is playing

    /// All players that matter, starting with the one macOS calls active.
    ///
    /// macOS only tells its own programs what is playing. `osascript` is one of them, and takes about a
    /// tenth of a second to answer.
    ///
    /// - Parameter others: Players to look at too, unless the active one is playing.
    @concurrent static func read(others: [MediaPlayer]) async -> [Playback] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", script] + others.map { "\($0.process):\($0.bundle)" }
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return [] }
        let data = try? output.fileHandleForReading.readToEnd()
        return data.flatMap { try? JSONDecoder().decode([Playback].self, from: $0) } ?? []
    }

    private nonisolated static let script = """
        ObjC.import('Foundation');
        const type = (name) => $.NSClassFromString(name);

        function playback(item, client) {
            if (item.isNil() || item.nowPlayingInfo.isNil()) return [];
            const value = (key, missing) => {
                const value = item.nowPlayingInfo.valueForKey('kMRMediaRemoteNowPlayingInfo' + key);
                if (value.isNil()) return missing;
                const number = value.js instanceof Date ? value.js.getTime() / 1000 : value.js;
                return isFinite(number) ? number : missing;
            };
            const app = client.parentApplicationBundleIdentifier;
            return [{
                player: {
                    process: client.processIdentifier,
                    bundle: client.bundleIdentifier.js,
                    app: app.isNil() ? null : app.js,
                },
                duration: value('Duration', 0),
                elapsed: value('ElapsedTime', 0),
                rate: value('PlaybackRate', 0),
                reportedAt: value('Timestamp', Date.now() / 1000),
            }];
        }

        function active() {
            const request = type('MRNowPlayingRequest');
            const path = request.localNowPlayingPlayerPath;
            return path.isNil() || path.client.isNil() ? [] : playback(request.localNowPlayingItem, path.client);
        }

        function other(process, bundle) {
            const client = type('MRClient').alloc.initWithProcessIdentifierBundleIdentifier(process, $(bundle));
            const path = type('MRPlayerPath').alloc.initWithOriginClientPlayer($(), client, $());
            const destination = type('MRDestination').alloc.initWithPlayerPath(path);
            const configuration = type('MRNowPlayingControllerConfiguration').alloc.initWithDestination(destination);
            configuration.requestPlaybackQueue = true;
            configuration.singleShot = true;
            const controller = type('MRNowPlayingController').alloc.initWithConfiguration(configuration);
            controller.beginLoadingUpdates;
            for (let i = 0; i < 20 && controller.response.isNil() && controller.lastError.isNil(); i++) {
                $.NSThread.sleepForTimeInterval(0.01);
            }
            if (controller.response.isNil()) return [];
            const known = controller.response.playerPath;
            return playback(
                controller.response._mostRelevantItem,
                known.isNil() || known.client.isNil() ? client : known.client
            );
        }

        function run(others) {
            $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
            const found = active();
            if (found.some((player) => player.rate > 0)) return JSON.stringify(found);
            for (const name of others) {
                const [process, bundle] = name.split(':');
                if (found.some((player) => player.player.process == process)) continue;
                try { found.push(...other(parseInt(process), bundle)); } catch {}
            }
            return JSON.stringify(found);
        }
        """
}
