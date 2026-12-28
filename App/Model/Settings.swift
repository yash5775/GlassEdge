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

    // Media
    var seeks = true
    var reversesMedia = false
    var doubleTapToPlay = false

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
        config.mediaEdge = !usesMediaEdge ? .off : seeks ? .seek : .skip
        config.reversesMedia = reversesMedia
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
              let merged = try? JSONSerialization.data(withJSONObject: standard.merging(saved) { $1 })
        else { return Settings() }
        return (try? JSONDecoder().decode(Settings.self, from: merged)) ?? Settings()
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    private static func fields(of data: Data) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
