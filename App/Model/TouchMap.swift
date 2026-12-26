import EdgeKit
import Foundation

/// What the picture of the trackpad shows besides the levels.
final class TouchMap: ObservableObject {
    /// Changes many times a second, so it is separate: only the view that draws the fingers watches it.
    final class Fingers: ObservableObject {
        @Published var touches: [Touch] = []
    }

    /// Something that was just done on an edge or corner.
    enum Gesture: Equatable {
        case slide(EdgeControl)
        case command(MediaCommand)
        case cornerTap(Corner, count: Int)
    }

    let fingers = Fingers()
    /// The latest gesture. It stays for a moment after it ended, long enough to read what it did.
    @Published private(set) var gesture: Gesture?
    /// What a finger is changing right now.
    @Published private(set) var activeControl: EdgeControl?

    private var fading: Task<Void, Never>?

    func show(_ event: EdgeEvent) {
        switch event {
        case .slideBegan(let control):
            activeControl = control
            present(.slide(control), staysUp: true)
        case .slideEnded:
            activeControl = nil
            if let gesture { present(gesture) }
        case .skip(let command), .mediaTap(let command): present(.command(command))
        case .cornerTap(let corner, let count): present(.cornerTap(corner, count: count))
        case .edgeTouched, .step, .scrubbed: break
        }
    }

    /// Not called `show`: `EdgeEvent` has a `cornerTap` too, so `show(.cornerTap(…))` would call itself.
    private func present(_ gesture: Gesture, staysUp: Bool = false) {
        self.gesture = gesture
        fading?.cancel()
        fading = staysUp ? nil : Task {
            guard (try? await Task.sleep(nanoseconds: 1_400_000_000)) != nil else { return }
            self.gesture = nil
        }
    }
}
