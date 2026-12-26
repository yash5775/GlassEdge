import CoreGraphics
import EdgeKit
import Foundation
import os

/// Resizes two neighboring windows together when the border between them is dragged.
///
/// macOS resizes the window whose edge was grabbed, as always. This keeps the other one next to it.
nonisolated final class LinkedResizing: Sendable {
    private let queue = DispatchQueue(label: "Linked resizing", qos: .userInteractive)
    private let isEnabled = OSAllocatedUnfairLock(initialState: false)

    func setEnabled(_ isEnabled: Bool) {
        self.isEnabled.withLock { $0 = isEnabled }
    }

    func mouseDown(at point: CGPoint) {
        guard isEnabled.withLock({ $0 }) else { return }
        queue.async { [self] in
            guard let divider = Divider.find(at: point, in: WindowList.onScreen()),
                  divider.leading.owner != getpid(), divider.trailing.owner != getpid()
            else { return }
            follow(divider)
        }
    }

    private func follow(_ divider: Divider) {
        var pair: (dragged: WindowInfo, neighbor: WindowInfo)?
        var neighborElement: AXElement?
        var isDragging = true

        while isDragging {
            isDragging = CGEventSource.buttonState(.combinedSessionState, button: .left)
            // The dragged window lags behind the pointer a little, so look once more after the release.
            usleep(isDragging ? 8_000 : 60_000)

            // The first window that changes is the one being dragged. From then on only the other one is
            // touched, or the two would keep correcting each other.
            if pair == nil {
                pair = [(divider.leading, divider.trailing), (divider.trailing, divider.leading)].first {
                    WindowList.frame(of: $0.0.id) != $0.0.frame
                }
                neighborElement = pair.flatMap { pair in
                    AXElement.application(pair.neighbor.owner).windows.first { $0.windowID == CGWindowID(pair.neighbor.id) }
                }
            }
            guard let pair, let neighborElement,
                  let frame = WindowList.frame(of: pair.dragged.id),
                  let wanted = divider.neighborFrame(afterResizing: pair.dragged.id, to: frame),
                  let actual = WindowList.frame(of: pair.neighbor.id),
                  !WindowLayout.isClose(actual, wanted, tolerance: 1)
            else { continue }
            neighborElement.follow(wanted, from: actual)
        }
    }
}
