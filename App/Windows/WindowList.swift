import CoreGraphics
import EdgeKit
import Foundation

/// The windows on screen, as the window server lists them. Needs no permission, and is fast enough to
/// ask while something is being dragged.
nonisolated enum WindowList {
    /// Ordinary windows, front to back. Menus, the Dock and other floating things are left out.
    static func onScreen() -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return windows.compactMap { window in
            guard window[kCGWindowLayer] as? Int == 0, window[kCGWindowAlpha] as? Double ?? 1 > 0,
                  let info = WindowInfo(window), info.frame.width >= 100, info.frame.height >= 60
            else { return nil }
            return info
        }
    }

    /// Whether one of GlassEdge's own windows is at a point.
    ///
    /// Accessibility answers questions about the app that asks on the thread that asks. SwiftUI only works
    /// on the main thread, so nothing else may ask about these windows.
    static func hasOwnWindow(at point: CGPoint) -> Bool {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]] ?? []
        return windows.contains { window in
            guard window[kCGWindowOwnerPID] as? Int32 == getpid() else { return false }
            return WindowInfo(window)?.frame.contains(point) ?? false
        }
    }

    static func frame(of id: Int) -> CGRect? {
        let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(id)) as? [[CFString: Any]]
        return windows?.first.flatMap(WindowInfo.init)?.frame
    }
}

nonisolated private extension WindowInfo {
    init?(_ window: [CFString: Any]) {
        guard let id = window[kCGWindowNumber] as? Int, let owner = window[kCGWindowOwnerPID] as? Int32,
              let bounds = window[kCGWindowBounds] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: bounds)
        else { return nil }
        self.init(id: id, owner: owner, frame: frame)
    }
}
