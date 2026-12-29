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
    /// A window got its old size back because it was dragged away.
    let restores: AsyncStream<Void>
    private let restoreSink: AsyncStream<Void>.Continuation

    private struct Placement {
        let element: AXElement
        let original: CGRect
        let placed: CGRect
        /// The part of the display the window was placed in.
        let area: CGRect
    }

    /// Every step waits for the other app to answer, so all of it happens away from the main thread.
    let queue = DispatchQueue(label: "Windows", qos: .userInteractive)
    /// Follows drags. A drag can take long, and must not hold up the queue above.
    private let drags = DispatchQueue(label: "Window drags", qos: .userInteractive)
    private let placements = OSAllocatedUnfairLock(initialState: [CGWindowID: Placement]())

    /// How far a window has to be dragged to get its old size back. Less is easily an accident.
    private static let pull: CGFloat = 10

    init() {
        (restores, restoreSink) = AsyncStream.makeStream()
    }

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
            let fitted = WindowLayout.fit(placed, in: area)
            if fitted != placed.origin {
                window.element.setPosition(fitted)
                placed.origin = fitted
            }
            window.element.raise()
            placements.withLock { [placed] in
                $0[window.id] = Placement(
                    element: window.element, original: original, placed: placed, area: area
                )
            }
        }
    }

    /// A window had to make room. It still counts as being where it was placed.
    func adjusted(_ id: CGWindowID, from old: CGRect, to new: CGRect) {
        placements.withLock {
            guard let placement = $0[id], WindowLayout.isClose(placement.placed, old) else { return }
            $0[id] = Placement(
                element: placement.element, original: placement.original, placed: new, area: placement.area
            )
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

    // MARK: - Dragging

    /// Gives a window its old size back when it's dragged away from where GlassEdge put it. macOS does the
    /// same with the windows it tiled itself.
    func mouseDown(at point: CGPoint) {
        guard placements.withLock({ !$0.isEmpty }) else { return }
        drags.async { [self] in
            guard let window = WindowList.onScreen().first(where: { $0.frame.contains(point) }),
                  let placement = placements.withLock({ $0[CGWindowID(window.id)] }),
                  WindowLayout.isClose(window.frame, placement.placed),
                  let dragged = waitForDrag(of: window)
            else { return }
            let pointer = Self.dragPointer
            placements.withLock { $0[CGWindowID(window.id)] = nil }

            let restored = WindowLayout.frame(
                restoring: placement.original.size, of: dragged, grabbedAt: point.x - window.frame.minX
            )
            placement.element.setSize(
                restored.size, at: WindowLayout.fit(restored, in: placement.area)
            ) {
                guard let pointer, let now = Self.dragPointer else { return restored.origin }
                return CGPoint(x: restored.minX + now.x - pointer.x, y: restored.minY + now.y - pointer.y)
            }
            restoreSink.yield()
        }
    }

    /// Waits until a window has been dragged a little, and returns where it is then. `nil` if the mouse
    /// button is released before that, or if the window changes its size instead.
    private func waitForDrag(of window: WindowInfo) -> CGRect? {
        var isPressed = true
        while isPressed {
            usleep(8_000)
            isPressed = Self.dragPointer != nil
            // The window lags behind the pointer a little, so look once more after the release.
            if !isPressed { usleep(60_000) }

            guard let frame = WindowList.frame(of: window.id), frame.size == window.frame.size else { return nil }
            let distance = hypot(frame.minX - window.frame.minX, frame.minY - window.frame.minY)
            if distance >= Self.pull { return frame }
        }
        return nil
    }

    /// Where the pointer is. `nil` while the left mouse button isn't pressed.
    private static var dragPointer: CGPoint? {
        guard CGEventSource.buttonState(.combinedSessionState, button: .left) else { return nil }
        return CGEvent(source: nil)?.location
    }
}
