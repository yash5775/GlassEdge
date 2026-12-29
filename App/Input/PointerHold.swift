import CoreGraphics
import Foundation

/// Keeps the pointer where it is, and out of sight, while a finger slides along an edge.
final class PointerHold {
    private var home: CGPoint?
    private var isHolding = false
    private var tap: EventTap?

    /// Needs the Accessibility permission.
    func setEnabled(_ isEnabled: Bool) {
        guard isEnabled != (tap != nil) else { return }
        end()
        tap?.invalidate()
        tap = isEnabled ? EventTap(for: [.mouseMoved], isEnabled: false) { _, _ in false } : nil
    }

    /// Notes where the pointer is when a finger lands. It has moved a little by the time it's clear
    /// that the finger is sliding.
    func remember() {
        home = CGEvent(source: nil)?.location
    }

    func begin() {
        guard !isHolding, let home, let tap else { return }
        isHolding = true
        tap.isEnabled = true
        CGAssociateMouseAndMouseCursorPosition(0)
        CGWarpMouseCursorPosition(home)
        Self.allowHidingInBackground
        CGDisplayHideCursor(CGMainDisplayID())
    }

    func end() {
        guard isHolding else { return }
        isHolding = false
        if let home { CGWarpMouseCursorPosition(home) }
        CGAssociateMouseAndMouseCursorPosition(1)
        CGDisplayShowCursor(CGMainDisplayID())
        tap?.isEnabled = false
    }

    /// Moves the pointer by a hair while nobody sees it, so that a player shows its controls. When it isn't over
    /// the player, it goes there until the slide ends.
    func stir(over window: CGRect) {
        guard isHolding, let home else { return }
        let point = window.contains(home) ? CGPoint(x: home.x + 1, y: home.y) : CGPoint(x: window.midX, y: window.midY)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cgSessionEventTap)
    }

    /// Only the active app may hide the pointer unless it asks for this.
    private static let allowHidingInBackground: Void = {
        let skyLight = PrivateFramework("SkyLight")
        guard let connection = skyLight.function("SLSMainConnectionID", as: (@convention(c) () -> Int32).self)?(),
              let set = skyLight.function(
                  "SLSSetConnectionProperty", as: (@convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32).self)
        else { return }
        _ = set(connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    }()
}
