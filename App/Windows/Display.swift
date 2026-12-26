import AppKit

/// A connected display. Unlike `NSScreen`, frames have their origin at the top left of the main display,
/// which is how Core Graphics and Accessibility see things.
struct Display {
    let id: CGDirectDisplayID
    let frame: CGRect
    /// The part windows may use, without the menu bar and the Dock.
    let area: CGRect

    static var all: [Display] {
        let screens = NSScreen.screens
        return screens.map { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            return Display(id: number ?? 0, frame: flip(screen.frame), area: flip(screen.visibleFrame))
        }
    }

    static var underPointer: Display? {
        guard let point = CGEvent(source: nil)?.location else { return nil }
        return all.first { $0.frame.contains(point) }
    }

    /// Turns a frame around, between a top-left and a bottom-left origin.
    static func flip(_ frame: CGRect) -> CGRect {
        let height = NSScreen.screens.first?.frame.maxY ?? 0
        return CGRect(x: frame.minX, y: height - frame.maxY, width: frame.width, height: frame.height)
    }

    /// The space macOS leaves around tiled windows: "Tiled windows have margins" in Desktop & Dock settings.
    static var tileMargin: CGFloat {
        let hasMargins = CFPreferencesCopyAppValue(
            "EnableTiledWindowMargins" as CFString, "com.apple.WindowManager" as CFString
        ) as? Bool
        return hasMargins ?? true ? 8 : 0
    }
}
