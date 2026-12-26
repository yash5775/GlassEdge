import CoreGraphics
import Foundation
import os

/// Decides which clicks and scrolling reach other apps.
///
/// - A tap that GlassEdge used doesn't click as well.
/// - Two fingers that swipe a window or a Dock icon don't scroll as well.
/// - Nothing scrolls while two fingers slide along an edge, or one along the edge of a Magic Mouse.
nonisolated final class InputFilter: @unchecked Sendable {
    let swipes: SwipeGestures
    private let onMouseDown: @Sendable (CGPoint) -> Void
    private var tap: EventTap?
    /// Buttons whose click was dropped. Their release has to go too.
    private var droppedButtons: Set<Int64> = []
    /// Whether the current scrolling belongs to a slide. It goes on for a while after the fingers lift.
    private var dropsScrolling = false
    /// Whether an app saw the current scrolling begin. If so, it has to see it end.
    private var hasPassedScrolling = false

    /// - Parameter onMouseDown: Called with the pointer's location for every click with the left button.
    init(swipes: SwipeGestures, onMouseDown: @escaping @Sendable (CGPoint) -> Void) {
        self.swipes = swipes
        self.onMouseDown = onMouseDown
    }

    /// Needs the Accessibility permission.
    @MainActor func setEnabled(_ isEnabled: Bool) {
        guard isEnabled != (tap != nil) else { return }
        tap?.invalidate()
        tap = nil
        droppedButtons = []
        guard isEnabled else { return }
        tap = EventTap(for: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .scrollWheel]) {
            [unowned self] type, event in keeps(type, event)
        }
    }

    private func keeps(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        switch type {
        case .leftMouseDown, .rightMouseDown:
            guard TouchInput.shared.keepsClick() else {
                droppedButtons.insert(button)
                return false
            }
            if type == .leftMouseDown { onMouseDown(event.location) }
            return true
        case .leftMouseUp, .rightMouseUp:
            return droppedButtons.remove(button) == nil
        case .scrollWheel:
            return keepsScrolling(event)
        default:
            return true
        }
    }

    private func keepsScrolling(_ event: CGEvent) -> Bool {
        let phase = CGScrollPhase(rawValue: UInt32(event.getIntegerValueField(.scrollWheelEventScrollPhase)))
        let isMomentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase) != 0
        let isSliding = TouchInput.shared.isSliding
        // The wheel of an ordinary mouse has no phases.
        let isWheel = !isMomentum && event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0
        if isWheel { return !isSliding && !swipes.consumes(event) }

        if phase == .began || phase == .mayBegin {
            dropsScrolling = false
            hasPassedScrolling = false
        }
        if isSliding, !dropsScrolling {
            dropsScrolling = true
            swipes.cancel()
        }
        if dropsScrolling {
            guard hasPassedScrolling, phase == .ended || phase == .cancelled else { return false }
            hasPassedScrolling = false
            return true
        }
        let keeps = !swipes.consumes(event)
        if keeps { hasPassedScrolling = true }
        return keeps
    }
}
