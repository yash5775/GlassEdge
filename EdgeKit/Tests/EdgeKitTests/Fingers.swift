import Foundation
@testable import EdgeKit

/// Plays finger movements into a recognizer, a frame every 10 ms, the way a trackpad reports them.
/// Positions are in millimetres from the bottom-left corner of a MacBook Air trackpad.
struct Fingers {
    static let width = 122.0
    static let height = 74.0

    var recognizer: EdgeRecognizer
    var keys: HeldKeys = []
    var isTyping = false
    private(set) var time = 0.0
    private(set) var events: [EdgeEvent] = []
    private var down: [Int: (x: Double, y: Double, diameter: Double)] = [:]

    init(_ kind: Pad.Kind = .trackpad, _ configure: (inout EdgeConfig) -> Void = { _ in }) {
        var config = EdgeConfig()
        configure(&config)
        let pad = kind == .trackpad
            ? Pad(kind: .trackpad, width: Self.width, height: Self.height)
            : Pad(kind: .mouse, width: 51, height: 90)
        recognizer = EdgeRecognizer(pad: pad, config: config)
    }

    mutating func land(_ id: Int = 1, x: Double, y: Double, diameter: Double = 8) {
        down[id] = (x, y, diameter)
        tick()
    }

    mutating func move(_ id: Int = 1, dx: Double = 0, dy: Double = 0, over duration: Double = 0.2) {
        let frames = max(Int(duration * 100), 1)
        for _ in 0..<frames {
            down[id]?.x += dx / Double(frames)
            down[id]?.y += dy / Double(frames)
            tick()
        }
    }

    mutating func moveTogether(_ ids: [Int], dx: Double = 0, dy: Double = 0, over duration: Double = 0.2) {
        let frames = max(Int(duration * 100), 1)
        for _ in 0..<frames {
            for id in ids {
                down[id]?.x += dx / Double(frames)
                down[id]?.y += dy / Double(frames)
            }
            tick()
        }
    }

    mutating func hold(_ duration: Double) {
        for _ in 0..<Int(duration * 100) { tick() }
    }

    mutating func lift(_ ids: Int...) {
        for id in ids.isEmpty ? Array(down.keys) : ids { down[id] = nil }
        tick()
    }

    /// Presses the pad until it clicks.
    mutating func press() {
        recognizer.disregard()
        tick()
    }

    mutating func tap(x: Double, y: Double) {
        land(x: x, y: y)
        hold(0.05)
        lift()
    }

    private mutating func tick() {
        time += 0.01
        let touches = down.map { id, finger in
            Touch(id: id, x: finger.x / recognizer.pad.width, y: finger.y / recognizer.pad.height,
                  diameter: finger.diameter)
        }
        events += recognizer.process(TouchFrame(time: time, touches: touches), keys: keys, isTyping: isTyping)
    }

    // MARK: - Reading the result

    func steps(_ control: EdgeControl, _ direction: StepDirection) -> Int {
        events.count { event in
            if case .step(control, direction, _) = event { true } else { false }
        }
    }

    var allSteps: Int {
        events.count { if case .step = $0 { true } else { false } }
    }

    var hasFineSteps: Bool {
        events.contains { if case .step(_, _, fine: true) = $0 { true } else { false } }
    }

    var began: [EdgeControl] {
        events.compactMap { if case .slideBegan(let control) = $0 { control } else { nil } }
    }

    var ended: [EdgeControl] {
        events.compactMap { if case .slideEnded(let control) = $0 { control } else { nil } }
    }

    var commands: [MediaCommand] {
        events.compactMap {
            switch $0 {
            case .skip(let command), .mediaTap(let command): command
            default: nil
            }
        }
    }

    var cornerTaps: [EdgeEvent] {
        events.filter { if case .cornerTap = $0 { true } else { false } }
    }

    var lastScrub: Double? {
        events.reversed().firstNonNil { if case .scrubbed(let offset) = $0 { offset } else { nil } }
    }
}

private extension Sequence {
    func firstNonNil<T>(_ transform: (Element) -> T?) -> T? {
        for element in self { if let value = transform(element) { return value } }
        return nil
    }
}
