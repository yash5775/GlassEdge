import CoreGraphics
import Foundation

/// Palms and thumbs touch the trackpad while someone types.
nonisolated enum Typing {
    /// Whether a key was pressed less than `pause` seconds ago. This only asks macOS when that was, never which
    /// key it was. The volume and brightness keys don't count, so GlassEdge's own key presses don't either.
    static func isGoingOn(pause: TimeInterval) -> Bool {
        pause > 0 && CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < pause
    }
}
