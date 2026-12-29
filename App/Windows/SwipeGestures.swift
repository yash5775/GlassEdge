import CoreGraphics
import EdgeKit
import Foundation
import os

/// Recognizes two-finger swipes on the top of a window and on the Dock.
///
/// Runs on the event taps' thread, because it has to decide right away whether scrolling goes through.
nonisolated final class SwipeGestures: @unchecked Sendable {
    enum Event: Sendable {
        /// The swipe now points somewhere else. Without a direction, lifting the fingers does nothing.
        case windowTurned(Window, SwipeTracker.Direction?)
        case windowLifted(Window, SwipeTracker.Direction?)
        case dock(AXElement, SwipeTracker.Direction)
    }

    struct Options {
        var windows = false
        var dock = false
        /// How long, in seconds, no swipe starts after a key was pressed.
        var typingPause = 0.0
    }

    let events: AsyncStream<Event>
    private let sink: AsyncStream<Event>.Continuation
    private let options = OSAllocatedUnfairLock(initialState: Options())

    private enum Target {
        case window(Window)
        case dock(AXElement)
    }

    private var target: Target?
    private var tracker = SwipeTracker(allowsDiagonals: false)
    /// Scrolling goes on for a while after the fingers lift. That part belongs to the swipe as well.
    private var dropsMomentum = false

    init() {
        (events, sink) = AsyncStream.makeStream()
    }

    func apply(_ options: Options) {
        self.options.withLock { $0 = options }
    }

    /// Whether a scroll event is part of a swipe. If so, nothing else gets to see it.
    func consumes(_ event: CGEvent) -> Bool {
        guard event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0 else { return dropsMomentum }

        switch CGScrollPhase(rawValue: UInt32(event.getIntegerValueField(.scrollWheelEventScrollPhase))) {
        case .began:
            if case .window(let window) = target { sink.yield(.windowLifted(window, nil)) }
            dropsMomentum = false
            target = findTarget(at: event.location)
            if case .window = target {
                tracker = SwipeTracker(allowsDiagonals: true)
            } else {
                tracker = SwipeTracker(allowsDiagonals: false)
            }
            return track(event)
        case .changed:
            return track(event)
        case .ended, .cancelled:
            guard let target else { return false }
            if case .window(let window) = target { sink.yield(.windowLifted(window, tracker.direction)) }
            self.target = nil
            dropsMomentum = true
            return true
        default:
            return false
        }
    }

    /// Lets go of the window or Dock icon, because the fingers turned out to do something else.
    func cancel() {
        if case .window(let window) = target { sink.yield(.windowLifted(window, nil)) }
        target = nil
    }

    private func track(_ event: CGEvent) -> Bool {
        guard let target else { return false }
        // "Natural" scrolling moves with the fingers. Otherwise it runs against them.
        let isNatural = UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
        let sign: CGFloat = isNatural ? 1 : -1
        let old = tracker.direction
        tracker.add(
            dx: sign * event.getDoubleValueField(.scrollWheelEventPointDeltaAxis2),
            dy: -sign * event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
        )

        switch target {
        case .window(let window):
            if tracker.direction != old { sink.yield(.windowTurned(window, tracker.direction)) }
        case .dock(let item):
            // One swipe does one thing, as soon as it's clear which.
            if old == nil, let direction = tracker.direction { sink.yield(.dock(item, direction)) }
        }
        return true
    }

    // MARK: - Finding what is under the pointer

    private func findTarget(at point: CGPoint) -> Target? {
        let options = options.withLock { $0 }
        guard options.dock || options.windows, !Typing.isGoingOn(pause: options.typingPause),
              !WindowList.hasOwnWindow(at: point)
        else { return nil }
        if options.dock, let item = dockItem(at: point) { return .dock(item) }
        if options.windows, let window = window(withTopAt: point) { return .window(window) }
        return nil
    }

    /// The app in the Dock under the pointer.
    private func dockItem(at point: CGPoint) -> AXElement? {
        // Asking the Dock takes a moment, so only do it close to the side it's on.
        let side = CFPreferencesCopyAppValue("orientation" as CFString, "com.apple.dock" as CFString) as? String
        var display: CGDirectDisplayID = 0, count: UInt32 = 0
        CGGetDisplaysWithPoint(point, 1, &display, &count)
        guard count > 0 else { return nil }
        let bounds = CGDisplayBounds(display)
        let distance = switch side {
        case "left": point.x - bounds.minX
        case "right": bounds.maxX - point.x
        default: bounds.maxY - point.y
        }
        guard distance < 150, let item = AXElement.at(point), item.role == "AXDockItem",
              item.subrole == "AXApplicationDockItem"
        else { return nil }
        return item
    }

    /// The window whose title bar or toolbar is under the pointer, as long as nothing there scrolls.
    private func window(withTopAt point: CGPoint) -> Window? {
        guard let info = WindowList.onScreen().first(where: { $0.frame.contains(point) }) else { return nil }
        let depth = point.y - info.frame.minY
        guard depth <= 52, var element = AXElement.at(point), element.pid == info.owner else { return nil }

        for _ in 0..<16 {
            switch element.role {
            case "AXWindow":
                return Window(element: element, id: CGWindowID(info.id), frame: info.frame)
            case "AXSheet", nil:
                return nil
            case let role? where Self.scrollingRoles.contains(role):
                // Apps built with web technology draw their title bar in a web view as big as the window.
                guard depth <= 30, let frame = element.frame,
                      WindowLayout.isClose(frame, info.frame, tolerance: 2)
                else { return nil }
            default:
                break
            }
            guard let parent = element.parent else { return nil }
            element = parent
        }
        return nil
    }

    private static let scrollingRoles: Set = [
        "AXScrollArea", "AXWebArea", "AXTable", "AXOutline", "AXList", "AXBrowser", "AXTextArea",
    ]
}
