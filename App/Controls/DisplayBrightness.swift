import CoreGraphics

/// Reads the brightness of displays macOS can control itself: built-in ones and Apple's own.
enum DisplayBrightness {
    static func level(of display: CGDirectDisplayID) -> Double? {
        var level: Float = 0
        return getBrightness?(display, &level) == 0 ? Double(level) : nil
    }

    static func isAdjustable(_ display: CGDirectDisplayID) -> Bool {
        canChangeBrightness?(display) ?? false
    }

    private static let framework = PrivateFramework("DisplayServices")
    private static let getBrightness = framework.function(
        "DisplayServicesGetBrightness",
        as: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32).self)
    private static let canChangeBrightness = framework.function(
        "DisplayServicesCanChangeBrightness", as: (@convention(c) (CGDirectDisplayID) -> Bool).self)
}
