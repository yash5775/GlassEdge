import AppKit
import EdgeKit

/// Carries out swipes on windows and window shortcuts.
final class WindowControl {
    /// Called when a swipe points at another place for a window.
    var onTurn: (() -> Void)?

    let mover = WindowMover()
    private(set) lazy var room = WindowRoom(mover: mover)
    private let preview = TargetPreview()

    func handle(_ event: SwipeGestures.Event) {
        switch event {
        case .windowTurned(let window, let direction):
            showPreview(for: window, direction)
            if direction != nil { onTurn?() }
        case .windowLifted(let window, let direction):
            preview.hide()
            switch direction {
            case nil: break
            case .down: mover.stepBack(window, minimizes: true)
            case let direction?: direction.target.map { place(window, at: $0) }
            }
        case .dock(let item, let direction):
            Task { await DockSwipe.perform(direction, on: item) }
        }
    }

    /// Places the window that has the keyboard, or puts it back where it was.
    func perform(_ command: WindowShortcuts.Command) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        Task {
            guard let window = await Window.focused(in: app.processIdentifier) else { return }
            switch command {
            case .place(let target): place(window, at: target)
            case .putBack: mover.stepBack(window, minimizes: false)
            }
        }
    }

    // MARK: - Placing

    private func place(_ window: Window, at target: WindowTarget) {
        guard let (frame, area) = destination(of: window, at: target) else { return }
        mover.move(window, to: frame, in: area)
    }

    private func showPreview(for window: Window, _ direction: SwipeTracker.Direction?) {
        let frame: CGRect? = switch direction {
        case nil: nil
        case .down: mover.original(of: window)
        case let direction?: direction.target.flatMap { destination(of: window, at: $0)?.frame }
        }
        if let frame { preview.show(frame, from: window.frame) } else { preview.hide() }
    }

    private func destination(of window: Window, at target: WindowTarget) -> (frame: CGRect, area: CGRect)? {
        let displays = Display.all
        let center = CGPoint(x: window.frame.midX, y: window.frame.midY)
        guard let display = displays.first(where: { $0.frame.contains(center) }) ?? displays.first else { return nil }

        let margin = Display.tileMargin
        let (target, area) = WindowLayout.destination(
            for: target, current: window.frame, area: display.area,
            others: displays.map(\.area).filter { $0 != display.area }, margin: margin
        )
        return (WindowLayout.frame(for: target, in: area, margin: margin, current: window.frame), area)
    }
}

private extension SwipeTracker.Direction {
    /// Where a window goes when it's swiped this way. Down has no place of its own.
    var target: WindowTarget? {
        switch self {
        case .up: .fill
        case .left: .leftHalf
        case .right: .rightHalf
        case .upLeft: .topLeft
        case .upRight: .topRight
        case .downLeft: .bottomLeft
        case .downRight: .bottomRight
        case .down: nil
        }
    }
}
