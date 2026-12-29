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
    ///   - position: In seconds, for `seek`.
    /// - Returns: Whether the player did it. Only a clear no counts as one, because not every player answers.
    @discardableResult
    static func send(_ command: Command, to player: MediaPlayer, position: Double? = nil) async -> Bool {
        guard let sendToClient, let client = createClient?(player.process, player.bundle as CFString)?.takeRetainedValue()
        else {
            if let position { setElapsedTime?(position) } else { send(command) }
            return true
        }
        let options = position.map { ["kMRMediaRemoteOptionPlaybackPosition": $0] as CFDictionary }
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
    /// - Parameter others: Players to look at too.
    @concurrent static func read(others: [MediaPlayer]) async -> [Playback] {
        guard let (_, output) = run("read", others) else { return [] }
        let data = try? output.readToEnd()
        return data.flatMap { try? JSONDecoder().decode([Playback].self, from: $0) } ?? []
    }

    /// Does the same, also tells which songs these are, and goes on telling whenever something changes. Ends
    /// when the task is cancelled.
    @concurrent static func follow(others: [MediaPlayer], onChange: @MainActor @Sendable ([Playback]) -> Void) async {
        guard let (process, output) = run("follow", others) else { return }
        await withTaskCancellationHandler {
            do {
                for try await line in output.bytes.lines {
                    guard let found = try? JSONDecoder().decode([Playback].self, from: Data(line.utf8)) else { continue }
                    await onChange(found)
                }
            } catch {}
        } onCancel: {
            process.terminate()
        }
    }

    /// The cover of what a player plays, as image data.
    @concurrent static func cover(of player: MediaPlayer) async -> Data? {
        guard let (_, output) = run("cover", [player]), let text = try? output.readToEnd() else { return nil }
        return Data(base64Encoded: text, options: .ignoreUnknownCharacters).flatMap { $0.isEmpty ? nil : $0 }
    }

    private nonisolated static func run(_ task: String, _ players: [MediaPlayer]) -> (Process, FileHandle)? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-l", "JavaScript", "-e", script, task] + players.map { "\($0.process):\($0.bundle)" }
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        return (process, output.fileHandleForReading)
    }

    private nonisolated static let script = """
        ObjC.import('Foundation');
        ObjC.import('unistd');
        const type = (name) => $.NSClassFromString(name);
        const key = (name) => 'kMRMediaRemoteNowPlayingInfo' + name;

        function playback(item, client, namesSong, isPaused) {
            if (item.isNil() || item.nowPlayingInfo.isNil()) return [];
            const value = (name, missing) => {
                const value = item.nowPlayingInfo.valueForKey(key(name));
                if (value.isNil()) return missing;
                const number = value.js instanceof Date ? value.js.getTime() / 1000 : value.js;
                return isFinite(number) ? number : missing;
            };
            const text = (name) => {
                const text = item.nowPlayingInfo.valueForKey(key(name));
                return text.isNil() ? '' : String(text.js);
            };
            const app = client.parentApplicationBundleIdentifier;
            const bundle = client.bundleIdentifier.js;
            // Not every player says what kind of thing it plays. Songs are from an album then, films aren't.
            const kind = text('StrictMediaType');
            const isSound = kind == 'audio' && !bundle.startsWith('com.apple.WebKit');
            const found = {
                player: {
                    process: client.processIdentifier,
                    bundle: bundle,
                    app: app.isNil() ? null : app.js,
                },
                duration: value('Duration', 0),
                elapsed: value('ElapsedTime', 0),
                rate: isPaused ? 0 : value('PlaybackRate', 0),
                reportedAt: value('Timestamp', Date.now() / 1000),
                isSoundOnly: isSound || kind != 'video' && text('Album') != '',
            };
            if (namesSong) found.song = { title: text('Title'), artist: text('Artist'), album: text('Album') };
            return [found];
        }

        function active(namesSong) {
            const request = type('MRNowPlayingRequest');
            const path = request.localNowPlayingPlayerPath;
            if (path.isNil() || path.client.isNil()) return [];
            // An iPhone that was paused goes on saying that it plays, but not in its answer.
            const isPaused = !request.localIsPlaying && hasPaused(answer(path));
            return playback(request.localNowPlayingItem, path.client, namesSong, isPaused);
        }

        // Paused or stopped. Not every player says what it does.
        function hasPaused(response) {
            return !response.isNil() && [2, 3].includes(Number(response.playbackState));
        }

        function pathTo(process, bundle) {
            const client = type('MRClient').alloc.initWithProcessIdentifierBundleIdentifier(process, $(bundle));
            return type('MRPlayerPath').alloc.initWithOriginClientPlayer($(), client, $());
        }

        // Asks one player what it plays. The cover only comes along when there is a size for it.
        function answer(path, coverSize) {
            const destination = type('MRDestination').alloc.initWithPlayerPath(path);
            const configuration = type('MRNowPlayingControllerConfiguration').alloc.initWithDestination(destination);
            configuration.requestPlaybackQueue = true;
            configuration.requestPlaybackState = true;
            configuration.singleShot = true;
            if (coverSize) {
                const request = type('MRPlaybackQueueRequest').alloc.initWithRange($.NSMakeRange(0, 1));
                request.includeMetadata = true;
                request.artworkWidth = coverSize;
                request.artworkHeight = coverSize;
                configuration.playbackQueueRequest = request;
            }
            const controller = type('MRNowPlayingController').alloc.initWithConfiguration(configuration);
            controller.beginLoadingUpdates;
            const rounds = coverSize ? 1000 : 100;
            for (let i = 0; i < rounds && controller.response.isNil() && controller.lastError.isNil(); i++) {
                $.NSThread.sleepForTimeInterval(0.002);
            }
            return controller.response;
        }

        function other(process, bundle, namesSong) {
            const path = pathTo(process, bundle);
            const response = answer(path);
            if (response.isNil()) return [];
            const known = response.playerPath;
            return playback(
                response._mostRelevantItem,
                known.isNil() || known.client.isNil() ? path.client : known.client,
                namesSong, hasPaused(response)
            );
        }

        function all(others, namesSong) {
            const found = active(namesSong);
            for (const [process, bundle] of others) {
                if (found.some((player) => player.player.process == process)) continue;
                try { found.push(...other(process, bundle, namesSong)); } catch {}
            }
            return found;
        }

        function follow(others) {
            const output = $.NSFileHandle.fileHandleWithStandardOutput;
            const parent = $.getppid();
            let last = '';
            // Ends by itself when GlassEdge is gone.
            for (let round = 0; $.getppid() == parent; round++) {
                // The active player is quick to ask, the others aren't.
                if (round % 2 == 0 || !others.length) {
                    const found = JSON.stringify(all(others, true));
                    if (found != last) output.writeData($(found + '\\n').dataUsingEncoding($.NSUTF8StringEncoding));
                    last = found;
                }
                $.NSThread.sleepForTimeInterval(0.5);
            }
        }

        function cover([process, bundle]) {
            const active = type('MRNowPlayingRequest').localNowPlayingPlayerPath;
            const isActive = !active.isNil() && !active.client.isNil() && active.client.processIdentifier == process;
            const response = answer(isActive ? active : pathTo(process, bundle), 300);
            if (response.isNil() || response._mostRelevantItem.isNil()) return '';
            const data = response._mostRelevantItem.nowPlayingInfo.valueForKey(key('ArtworkData'));
            return data.isNil() ? '' : data.base64EncodedStringWithOptions(0).js;
        }

        function run([task, ...names]) {
            $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
            const players = names.map((name) => name.split(':')).map(([process, bundle]) => [parseInt(process), bundle]);
            if (task == 'follow') return follow(players);
            return task == 'cover' ? cover(players[0]) : JSON.stringify(all(players, false));
        }
        """
}
