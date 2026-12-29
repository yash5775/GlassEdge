import EdgeKit
import Foundation

/// Everything that can be changed in the panel.
struct Settings: Codable, Equatable {
    enum ActiveArea: String, Codable, CaseIterable {
        case whole, threeQuarters, half, quarter
    }

    enum Appearance: String, Codable, CaseIterable {
        case automatic, light, dark
    }

    /// Where the media buttons are.
    enum MediaButtons {
        /// On the same edge as the slide.
        case withTrack
        /// On the other one.
        case separate
        case off
    }

    var isPaused = false

    // Main view
    var haptics = Haptics.Strength.medium
    var corners: [Corner: CornerAction] = [.topRight: .mute]
    var usesVolumeEdge = true
    var usesBrightnessEdge = true
    var usesMediaEdge = true
    var usesKeyLightEdge = true
    var sensitivity = 2.0
    /// In millimetres.
    var edgeWidth = 9.0

    // Edges
    var swapSides = false
    var swapTopAndBottom = false
    var activeArea = ActiveArea.whole
    var slidesWithTwoFingers = false
    var requiresModifier = false

    // While sliding
    var holdsPointer = true
    var fineControl = true
    var alwaysFine = false
    var monitorBrightness = true

    // While typing
    /// How long, in seconds, the trackpad's edges, corners and swipes do nothing after a key was pressed.
    var typingPause = 1.0

    // Media
    var mediaSlide = EdgeConfig.MediaSlide.seek
    var usesMediaButtons = true
    /// Whether the buttons are on the other edge than the slide.
    var splitsMedia = false
    var doubleTapToPlay = false

    // Lyrics
    /// Off until someone wants it, because the name of each song is sent to lrclib.net to find its words.
    var showsLyrics = false
    /// Whether the colors of the cover are strong behind the words, or soft.
    var brightLyrics = false
    var lyricsOnEveryDisplay = false
    /// Whether windows move down a little, so that nothing of them is behind the words.
    var lyricsMakeRoom = true

    // Windows
    var windowSwipes = true
    var dockSwipes = true
    var linkedResizing = true
    var windowShortcuts = false
    /// Whether the trackpad ticks while a window moves, as strongly as `haptics` says.
    var windowHaptics = true

    // General
    var usesMagicMouse = false
    var appearance = Appearance.automatic
    var checksForUpdates = true

    var mediaButtons: MediaButtons {
        get { !usesMediaButtons ? .off : splitsMedia ? .separate : .withTrack }
        set {
            usesMediaButtons = newValue != .off
            splitsMedia = newValue == .separate
        }
    }

    var lyrics: LiveLyrics.Options {
        .init(
            isEnabled: showsLyrics, isBright: brightLyrics, isOnEveryDisplay: lyricsOnEveryDisplay,
            makesRoom: lyricsMakeRoom
        )
    }

    /// Whether anything is there for media. Its slide and its buttons can also be switched off one by one.
    var isMediaOn: Bool { usesMediaEdge && (mediaSlide != .off || usesMediaButtons) }

    mutating func toggleMedia() {
        usesMediaEdge = !isMediaOn
        // With both parts off, switching media on would change nothing.
        if usesMediaEdge, !isMediaOn {
            mediaSlide = .seek
            usesMediaButtons = true
        }
    }

    var edgeConfig: EdgeConfig {
        var config = EdgeConfig()
        config.edgeWidth = edgeWidth
        config.sensitivity = sensitivity
        config.activeArea = switch activeArea {
        case .whole: 1
        case .threeQuarters: 0.75
        case .half: 0.5
        case .quarter: 0.25
        }
        config.swapSides = swapSides
        config.swapTopAndBottom = swapTopAndBottom
        config.usesVolumeEdge = usesVolumeEdge
        config.usesBrightnessEdge = usesBrightnessEdge
        config.usesKeyLightEdge = usesKeyLightEdge
        config.mediaSlide = usesMediaEdge ? mediaSlide : .off
        config.usesMediaButtons = usesMediaEdge && usesMediaButtons
        config.splitsMedia = splitsMedia
        config.doubleTapToPlay = doubleTapToPlay
        config.corners = Set(corners.keys)
        config.slidesWithTwoFingers = slidesWithTwoFingers
        config.requiresModifier = requiresModifier
        config.fineControl = fineControl
        config.alwaysFine = alwaysFine
        return config
    }

    // MARK: - Saving

    private static let key = "settings"

    static func load(from defaults: UserDefaults = .standard) -> Settings {
        guard let data = defaults.data(forKey: key), let saved = fields(of: data),
              let standard = (try? JSONEncoder().encode(Settings())).flatMap(fields),
              // Settings that were added since are missing from the saved ones.
              let merged = try? JSONSerialization.data(withJSONObject: standard.merging(updated(saved)) { $1 })
        else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: merged)) ?? Settings()
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    /// Up to version 1.1.1 one switch, `seeks`, decided about the slide and the buttons together. While it was
    /// off, a swipe changed the track, and the only tap was the double-tap that plays.
    private static func updated(_ saved: [String: Any]) -> [String: Any] {
        guard saved["mediaSlide"] == nil, saved["seeks"] as? Bool == false else { return saved }
        var saved = saved
        saved["mediaSlide"] = EdgeConfig.MediaSlide.skip.rawValue
        saved["usesMediaButtons"] = saved["doubleTapToPlay"] ?? false
        return saved
    }

    private static func fields(of data: Data) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
