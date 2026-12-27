import AppKit

/// Something a double-tap on a corner can do.
enum CornerAction: String, Codable, Identifiable {
    case mute, muteMicrophone, playPause, nextTrack
    case speed2, speed4, speed8, speed16
    case missionControl, appWindows, showDesktop, spotlight
    case screenshot, lockScreen, sleepDisplay

    /// All of them, the way the menu lists them.
    static let groups: [[CornerAction]] = [
        [.mute, .muteMicrophone, .playPause, .nextTrack],
        [.speed2, .speed4, .speed8, .speed16],
        [.missionControl, .appWindows, .showDesktop, .spotlight],
        [.screenshot, .lockScreen, .sleepDisplay],
    ]

    var id: Self { self }

    var title: String {
        switch self {
        case .mute: "Mute Sound"
        case .muteMicrophone: "Mute Microphone"
        case .playPause: "Play or Pause"
        case .nextTrack: "Next Track"
        case .speed2: "Speed 2×"
        case .speed4: "Speed 4×"
        case .speed8: "Speed 8×"
        case .speed16: "Speed 16×"
        case .missionControl: "Mission Control"
        case .appWindows: "App Windows"
        case .showDesktop: "Show Desktop"
        case .spotlight: "Spotlight"
        case .screenshot: "Screenshot"
        case .lockScreen: "Lock Screen"
        case .sleepDisplay: "Sleep Display"
        }
    }

    var symbol: String {
        switch self {
        case .mute: "speaker.slash.fill"
        case .muteMicrophone: "mic.slash.fill"
        case .playPause: "playpause.fill"
        case .nextTrack: "forward.fill"
        case .speed2, .speed4, .speed8, .speed16: "hare.fill"
        case .missionControl: "rectangle.3.group"
        case .appWindows: "macwindow.on.rectangle"
        case .showDesktop: "menubar.dock.rectangle"
        case .spotlight: "magnifyingglass"
        case .screenshot: "camera.viewfinder"
        case .lockScreen: "lock.fill"
        case .sleepDisplay: "moon.fill"
        }
    }
}

/// Carries out corner actions, with the same means macOS itself uses for each of them.
final class CornerActions {
    private let nowPlaying: NowPlaying
    private let microphone: Microphone

    init(nowPlaying: NowPlaying, microphone: Microphone) {
        self.nowPlaying = nowPlaying
        self.microphone = microphone
    }

    func perform(_ action: CornerAction) {
        switch action {
        case .mute: MediaKey.mute.press()
        case .muteMicrophone: microphone.isMuted.toggle()
        case .playPause: nowPlaying.send(.playPause)
        case .nextTrack: nowPlaying.send(.next)
        case .speed2: nowPlaying.toggleSpeed(2)
        case .speed4: nowPlaying.toggleSpeed(4)
        case .speed8: nowPlaying.toggleSpeed(8)
        case .speed16: nowPlaying.toggleSpeed(16)
        case .missionControl: DockCommand.missionControl.send()
        case .appWindows: DockCommand.appWindows.send()
        case .showDesktop: DockCommand.showDesktop.send()
        case .spotlight: pressSpotlightShortcut()
        case .screenshot: openScreenshotTool()
        case .lockScreen: _ = Self.lockScreen?()
        case .sleepDisplay: sleepDisplay()
        }
    }

    /// Presses the shortcut that is set in Keyboard settings, or Command-Space when it was never changed.
    private func pressSpotlightShortcut() {
        var key = 49, modifiers = Int(CGEventFlags.maskCommand.rawValue)
        let shortcuts = CFPreferencesCopyAppValue(
            "AppleSymbolicHotKeys" as CFString, "com.apple.symbolichotkeys" as CFString
        ) as? [String: Any]
        if let spotlight = shortcuts?["64"] as? [String: Any],
           let value = spotlight["value"] as? [String: Any],
           let parameters = value["parameters"] as? [Int], parameters.count == 3 {
            (key, modifiers) = (parameters[1], parameters[2])
        }
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: isDown)
            event?.flags = CGEventFlags(rawValue: UInt64(modifiers))
            event?.post(tap: .cghidEventTap)
        }
    }

    private func openScreenshotTool() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.screenshot.launcher")
        else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func sleepDisplay() {
        Task {
            // The finger is still leaving the trackpad, and any touch wakes the display again.
            try? await Task.sleep(nanoseconds: 600_000_000)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["displaysleepnow"]
            try? process.run()
        }
    }

    private static let lockScreen = PrivateFramework("login").function(
        "SACLockScreenImmediate", as: (@convention(c) () -> Int32).self)
}
