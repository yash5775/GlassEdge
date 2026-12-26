import CoreGraphics
import EdgeKit
import Foundation
import os

/// A window of another app, and where it was when it was found.
nonisolated struct Window: Sendable {
    let element: AXElement
    let id: CGWindowID
    let frame: CGRect

    init(element: AXElement, id: CGWindowID, frame: CGRect) {
        self.element = element
        self.id = id
        self.frame = frame
    }

    /// The window that has the keyboard in an app. Waits for the app to answer.
    @concurrent static func focused(in pid: pid_t) async -> Window? {
        guard let element = AXElement.application(pid).focusedWindow, let id = element.windowID,
              let frame = element.frame
        else { return nil }
        return Window(element: element, id: id, frame: frame)
    }
}

/// Moves windows, and remembers where they were before.
nonisolated final class WindowMover: Sendable {
    private struct Placement {
        var original: CGRect
        var placed: CGRect
    }

    /// Every step waits for the other app to answer, so all of it happens away from the main thread.
    private let queue = DispatchQueue(label: "Windows", qos: .userInteractive)
    private let placements = OSAllocatedUnfairLock(initialState: [CGWindowID: Placement]())

    /// Where a window was before GlassEdge moved it. `nil` if it was moved by hand since.
    func original(of window: Window) -> CGRect? {
        guard let placement = placements.withLock({ $0[window.id] }),
              WindowLayout.isClose(window.frame, placement.placed)
        else { return nil }
        return placement.original
    }

    /// - Parameter area: The part of the display the window has to stay in.
    func move(_ window: Window, to frame: CGRect, in area: CGRect) {
        queue.async { [self] in
            guard !window.element.isFullScreen else { return }
            let original = original(of: window) ?? window.frame
            window.element.setFrame(frame)

            // Some windows can't get that small. Keep those from sticking out of the display.
            var placed = window.element.frame ?? frame
            let fitted = CGPoint(
                x: max(min(placed.minX, area.maxX - placed.width), area.minX),
                y: max(min(placed.minY, area.maxY - placed.height), area.minY)
            )
            if fitted != placed.origin {
                window.element.setPosition(fitted)
                placed.origin = fitted
            }
            window.element.raise()
            placements.withLock { [placed] in $0[window.id] = Placement(original: original, placed: placed) }
        }
    }

    /// Leaves full screen, or puts a window back where it was. With `minimizes`, a window that hasn't
    /// been moved goes to the Dock instead.
    func stepBack(_ window: Window, minimizes: Bool) {
        queue.async { [self] in
            if window.element.isFullScreen {
                window.element.isFullScreen = false
            } else if let original = original(of: window) {
                window.element.setFrame(original)
                placements.withLock { $0[window.id] = nil }
            } else if minimizes {
                window.element.isMinimized = true
            }
        }
    }
}
