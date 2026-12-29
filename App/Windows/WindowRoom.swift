import CoreGraphics
import EdgeKit
import Foundation
import os

/// Keeps windows out from under something at the top of a display, the way they stay clear of the Dock.
///
/// macOS has no way to ask for such a place. So windows that would be behind it are moved down a little, and get
/// their old size back when it's gone.
nonisolated final class WindowRoom: Sendable {
    struct Strip: Sendable, Equatable {
        /// What has to stay free. The origin is at the top left, as everywhere with windows.
        let frame: CGRect
        /// The part of its display that windows may use.
        let area: CGRect
    }

    private struct Guest {
        let element: AXElement
        let original: CGRect
        let placed: CGRect
        /// How often it had to be moved from the same place. Some apps put their windows back.
        var tries = 1
    }

    private struct State {
        var strips: [Strip] = []
        var guests: [Int: Guest] = [:]
        /// Windows that can't make room, and where they were then.
        var stubborn: [Int: CGRect] = [:]
        /// Windows whose app didn't answer, how often, and when to ask again. It may only be busy.
        var silent: [Int: (times: Int, next: DispatchTime)] = [:]
        /// Goes up whenever the strips change, so that only one watch goes on.
        var round = 0
    }

    private let mover: WindowMover
    private let state = OSAllocatedUnfairLock(initialState: State())

    /// How often it looks for windows that were opened or moved since. Looking takes about a millisecond.
    private static let pause = 0.6

    init(mover: WindowMover) {
        self.mover = mover
    }

    /// - Parameter strips: Everything that has to stay free from now on.
    func keepFree(_ strips: [Strip]) {
        mover.queue.async { [self] in
            guard strips != state.withLock({ $0.strips }) else { return }
            putBack()
            let round = state.withLock {
                $0.strips = strips
                $0.stubborn = [:]
                $0.silent = [:]
                $0.round += 1
                return $0.round
            }
            watch(in: round)
        }
    }

    /// For when GlassEdge quits. Waits until every window has its old size.
    func giveUp() {
        mover.queue.sync {
            putBack()
            state.withLock { $0 = State(round: $0.round + 1) }
        }
    }

    private func watch(in round: Int) {
        let now = state.withLock { $0 }
        guard now.round == round, !now.strips.isEmpty else { return }
        clear(now.strips)
        mover.queue.asyncAfter(deadline: .now() + Self.pause) { [weak self] in self?.watch(in: round) }
    }

    // MARK: - Windows

    private func clear(_ strips: [Strip]) {
        // While someone drags a window, it's theirs.
        guard !CGEventSource.buttonState(.combinedSessionState, button: .left) else { return }
        let found = guests(under: strips)
        guard !found.isEmpty else { return }
        // They may be on their way somewhere, for example when macOS makes them fill the display.
        usleep(120_000)
        for (window, wanted, area) in found where WindowList.frame(of: window.id) == window.frame {
            move(window, to: wanted, in: area)
        }
    }

    /// The windows that are behind a strip, and where they should go.
    private func guests(under strips: [Strip]) -> [(window: WindowInfo, wanted: CGRect, area: CGRect)] {
        let state = state.withLock { $0 }
        return WindowList.onScreen().compactMap { window in
            guard window.owner != getpid(), state.stubborn[window.id] != window.frame,
                  state.silent[window.id].map({ $0.next <= .now() }) ?? true
            else { return nil }
            for strip in strips {
                if let frame = WindowLayout.frame(window.frame, clearing: strip.frame, in: strip.area) {
                    return (window, frame, strip.area)
                }
            }
            return nil
        }
    }

    private func move(_ window: WindowInfo, to wanted: CGRect, in area: CGRect) {
        let id = CGWindowID(window.id)
        let earlier = state.withLock { $0.guests[window.id] }
        let tries = earlier.map { WindowLayout.isClose($0.original, window.frame, tolerance: 1) ? $0.tries + 1 : 1 } ?? 1
        guard let element = AXElement.application(window.owner).windows.first(where: { $0.windowID == id }) else {
            return state.withLock {
                let times = ($0.silent[window.id]?.times ?? 0) + 1
                $0.silent[window.id] = (times, .now() + .seconds(min(times, 10)))
            }
        }
        guard tries <= 3, !element.isFullScreen else {
            return state.withLock { $0.stubborn[window.id] = window.frame }
        }

        element.setFrame(wanted)
        let placed = element.frame ?? wanted
        guard placed.minY > wanted.minY - 2, placed.maxY <= max(area.maxY, window.frame.maxY) + 1 else {
            // It can't get lower than this. Better a part of it is covered than cut off at the bottom.
            element.setFrame(window.frame)
            let frame = WindowList.frame(of: window.id) ?? window.frame
            return state.withLock { $0.stubborn[window.id] = frame }
        }
        mover.adjusted(id, from: window.frame, to: placed)
        state.withLock {
            $0.guests[window.id] = Guest(element: element, original: window.frame, placed: placed, tries: tries)
        }
    }

    private func putBack() {
        let guests = state.withLock { state in
            defer { state.guests = [:] }
            return state.guests
        }
        for (id, guest) in guests {
            // One that was moved by hand since stays where it is.
            guard let frame = guest.element.frame, WindowLayout.isClose(frame, guest.placed, tolerance: 4) else { continue }
            guest.element.setFrame(guest.original)
            mover.adjusted(CGWindowID(id), from: guest.placed, to: guest.original)
        }
    }
}
