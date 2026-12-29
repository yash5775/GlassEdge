import Foundation

/// What the recognizer found in the touches.
public enum EdgeEvent: Sendable, Equatable {
    /// A finger landed on an edge. Nothing is decided yet.
    case edgeTouched
    case slideBegan(EdgeControl)
    case step(EdgeControl, StepDirection, fine: Bool)
    /// How far the finger has moved along the media edge since the slide began, in pad widths.
    case scrubbed(offset: Double)
    case skip(MediaCommand)
    case slideEnded(EdgeControl)
    case cornerTap(Corner, count: Int)
    case mediaTap(MediaCommand)
}

/// Turns raw touches on one trackpad or Magic Mouse into slides, swipes and taps on its edges.
///
/// Only a single finger that lands on an edge and then moves along it counts, or two fingers if the
/// configuration asks for that. Anything else,
/// such as pointing, scrolling, resting a thumb or brushing the pad with a palm, is left alone
/// until every finger involved has lifted.
public struct EdgeRecognizer: Sendable {
    /// Distances are in millimetres and times in seconds.
    enum Tuning {
        /// Travel before a touch counts as a slide.
        static let slideStart = 2.5
        /// A slide has to follow its edge this much more than it crosses it.
        static let slideDominance = 1.5
        /// A finger that waits longer than this before moving is resting, not sliding.
        static let decisionTime = 0.8
        static let tapTime = 0.3
        static let tapTravel = 2.0
        static let doubleTapGap = 0.4
        /// A tap this soon after pointing is a click on whatever was pointed at.
        static let pointingPause = 0.7
        /// A swipe this long changes the track, at any sensitivity: it does one thing, however far it goes.
        static let skipTravel = 8.0
        /// An older finger that stays within `restTravel` for `restTime` is resting.
        static let restTime = 0.3
        static let restTravel = 1.5
        /// Two fingers that belong together land about this close in time, and this close to each other.
        static let pairTime = 0.15
        static let pairGap = 40.0
        static let palmDiameter = 20.0
        static let stepsPerHeight = 16.0
    }

    public var config: EdgeConfig
    public let pad: Pad

    private var fingers: [Int: Finger] = [:]
    private var phase = Phase.idle
    private var lastTap: Tap?
    /// When the pad was last used for something other than its edges.
    private var lastPointing = -TimeInterval.infinity

    public init(pad: Pad, config: EdgeConfig = EdgeConfig()) {
        self.pad = pad
        self.config = config
    }

    public var isSliding: Bool {
        if case .sliding = phase { true } else { false }
    }

    /// Feeds in the next frame. Frames must arrive in time order.
    ///
    /// - Parameter isTyping: Whether someone is typing. Nothing counts then, a slide that is going on ends, and
    ///   fingers that are down are left alone until they lift, however long that takes.
    public mutating func process(_ frame: TouchFrame, keys: HeldKeys = [], isTyping: Bool = false) -> [EdgeEvent] {
        let touches = frame.touches.filter { $0.diameter < Tuning.palmDiameter }
        let landed = track(touches, at: frame.time)

        if isTyping {
            let events = endSlide()
            phase = touches.isEmpty ? .idle : .ignoring
            lastTap = nil
            return events
        }

        if !landed.isEmpty, !isSliding, let pair = pair(in: touches, at: frame.time) {
            phase = .watchingPair(pair.0, pair.1)
            return [.edgeTouched]
        }

        switch phase {
        case .idle:
            return begin(landed, at: frame.time)
        case .ignoring:
            if !touches.isEmpty { lastPointing = frame.time }
            settle(at: frame.time)
            return []
        case .watching(let id):
            return watch(id, landed: landed, touches: touches, keys: keys, at: frame.time)
        case .watchingPair(let first, let second):
            return watch(first, second, landed: landed, touches: touches, keys: keys, at: frame.time)
        case .sliding(let slide):
            return follow(slide, landed: landed, touches: touches, keys: keys, at: frame.time)
        }
    }

    /// A finger is on an edge, but it isn't clear yet whether it taps, slides or just rests.
    public var isWatching: Bool {
        if case .watching = phase { true } else { false }
    }

    /// Leaves a finger that is still being watched alone until it lifts. Call this when the pad was
    /// physically pressed, because a finger that clicks isn't tapping.
    public mutating func disregard() {
        switch phase {
        case .watching, .watchingPair: phase = .ignoring
        case .idle, .ignoring, .sliding: break
        }
    }

    /// Drops whatever is going on, for example when the device disappears.
    public mutating func cancel() -> [EdgeEvent] {
        defer {
            fingers = [:]
            phase = .idle
            lastTap = nil
        }
        return endSlide()
    }

    private func endSlide() -> [EdgeEvent] {
        if case .sliding(let slide) = phase { [.slideEnded(slide.control)] } else { [] }
    }

    // MARK: - Fingers

    private struct Finger {
        let start: Point
        let startTime: TimeInterval
        var point: Point
        /// Greatest distance from `start` so far.
        var travel = 0.0
        var restPoint: Point
        var restingSince: TimeInterval

        init(_ point: Point, at time: TimeInterval) {
            start = point
            startTime = time
            self.point = point
            restPoint = point
            restingSince = time
        }

        mutating func move(to point: Point, at time: TimeInterval) {
            self.point = point
            travel = max(travel, point.distance(to: start))
            if point.distance(to: restPoint) > Tuning.restTravel {
                restPoint = point
                restingSince = time
            }
        }

        func isResting(at time: TimeInterval) -> Bool {
            time - restingSince > Tuning.restTime
        }
    }

    /// A position on the pad in millimetres from its bottom-left corner.
    private struct Point {
        var x: Double
        var y: Double

        func distance(to other: Point) -> Double {
            hypot(x - other.x, y - other.y)
        }
    }

    private enum Phase {
        case idle
        /// Fingers are down, but not for us.
        case ignoring
        /// One finger is on an edge and may turn into a slide or a tap.
        case watching(Int)
        /// Two fingers landed together, at least one of them on an edge, and may turn into a slide.
        case watchingPair(Int, Int)
        case sliding(Slide)
    }

    private struct Slide {
        let finger: Int
        /// The second finger of a slide that takes two.
        var partner: Int?
        let edge: Edge
        let control: EdgeControl
        /// Where the finger landed, along the edge.
        let origin: Double
        var last: Double
        /// Travel that hasn't turned into a step yet.
        var remainder = 0.0
        var hasSkipped = false
    }

    private struct Tap {
        enum Target: Equatable {
            case corner(Corner)
            case play
        }

        let target: Target
        let time: TimeInterval
    }

    /// Updates the known fingers and returns the ones that just landed. Lifted fingers stay in
    /// `fingers` until the phase that owns them has looked at them.
    private mutating func track(_ touches: [Touch], at time: TimeInterval) -> [Int] {
        var landed: [Int] = []
        for touch in touches {
            let point = Point(x: touch.x * pad.width, y: touch.y * pad.height)
            if fingers[touch.id] != nil {
                fingers[touch.id]?.move(to: point, at: time)
            } else {
                fingers[touch.id] = Finger(point, at: time)
                landed.append(touch.id)
            }
        }
        let down = Set(touches.map(\.id))
        let owned: Int? = switch phase {
        case .watching(let id): id
        case .sliding(let slide): slide.finger
        case .idle, .ignoring, .watchingPair: nil
        }
        fingers = fingers.filter { down.contains($0.key) || $0.key == owned }
        return landed
    }

    private mutating func settle(at time: TimeInterval) {
        if fingers.values.allSatisfy({ $0.isResting(at: time) }) { phase = .idle }
    }

    // MARK: - Phases

    private mutating func begin(_ landed: [Int], at time: TimeInterval) -> [EdgeEvent] {
        guard let id = landed.first else { return [] }
        let othersRest = fingers.allSatisfy { $0.key == id || $0.value.isResting(at: time) }
        guard landed.count == 1, othersRest, let finger = fingers[id], isUsable(zone(at: finger.start)) else {
            phase = .ignoring
            return []
        }
        phase = .watching(id)
        return [.edgeTouched]
    }

    private mutating func watch(
        _ id: Int, landed: [Int], touches: [Touch], keys: HeldKeys, at time: TimeInterval
    ) -> [EdgeEvent] {
        guard let finger = fingers[id], landed.isEmpty else {
            phase = .ignoring
            return []
        }

        guard touches.contains(where: { $0.id == id }) else {
            fingers[id] = nil
            phase = .idle
            let isTap = time - finger.startTime <= Tuning.tapTime && finger.travel <= Tuning.tapTravel
            return isTap ? tap(finger, keys: keys, at: time) : []
        }

        let dx = finger.point.x - finger.start.x
        let dy = finger.point.y - finger.start.y
        guard max(abs(dx), abs(dy)) >= Tuning.slideStart else {
            if time - finger.startTime > Tuning.decisionTime { phase = .ignoring }
            return []
        }

        guard !config.slidesWithTwoFingers, let edge = edge(from: finger.start, dx: dx, dy: dy), allowsSlide(keys)
        else {
            phase = .ignoring
            return []
        }
        return startSlide(of: id, with: nil, along: edge, keys: keys)
    }

    private mutating func watch(
        _ first: Int, _ second: Int, landed: [Int], touches: [Touch], keys: HeldKeys, at time: TimeInterval
    ) -> [EdgeEvent] {
        guard landed.isEmpty, let a = fingers[first], let b = fingers[second] else {
            phase = touches.isEmpty ? .idle : .ignoring
            return []
        }
        let (ax, ay) = (a.point.x - a.start.x, a.point.y - a.start.y)
        let (bx, by) = (b.point.x - b.start.x, b.point.y - b.start.y)
        let dx = (ax + bx) / 2, dy = (ay + by) / 2
        guard max(abs(dx), abs(dy)) >= Tuning.slideStart else {
            if time - max(a.startTime, b.startTime) > Tuning.decisionTime { phase = .ignoring }
            return []
        }

        // Fingers that move apart are zooming or rotating.
        if ax * bx + ay * by > 0, allowsSlide(keys) {
            if let edge = edge(from: a.start, dx: dx, dy: dy) {
                return startSlide(of: first, with: second, along: edge, keys: keys)
            }
            if let edge = edge(from: b.start, dx: dx, dy: dy) {
                return startSlide(of: second, with: first, along: edge, keys: keys)
            }
        }
        phase = .ignoring
        return []
    }

    /// The two fingers that just landed together, if slides take two and one of them is on an edge.
    private func pair(in touches: [Touch], at time: TimeInterval) -> (Int, Int)? {
        guard config.slidesWithTwoFingers else { return nil }
        let active = touches.map(\.id).filter { fingers[$0]?.isResting(at: time) == false }
        guard active.count == 2, let a = fingers[active[0]], let b = fingers[active[1]],
              abs(a.startTime - b.startTime) <= Tuning.pairTime, a.start.distance(to: b.start) <= Tuning.pairGap,
              [a, b].contains(where: { finger in
                  let zone = zone(at: finger.start)
                  return zone.side != nil || zone.cap.map(config.slides) == true
              })
        else { return nil }
        return (active[0], active[1])
    }

    private mutating func startSlide(of id: Int, with partner: Int?, along edge: Edge, keys: HeldKeys) -> [EdgeEvent] {
        guard let finger = fingers[id] else { return [] }
        let origin = along(edge, finger.start)
        let slide = Slide(
            finger: id, partner: partner, edge: edge, control: config.control(for: edge), origin: origin, last: origin
        )
        phase = .sliding(slide)
        return [.slideBegan(slide.control)] + advance(slide, to: finger.point, keys: keys)
    }

    private mutating func follow(
        _ slide: Slide, landed: [Int], touches: [Touch], keys: HeldKeys, at time: TimeInterval
    ) -> [EdgeEvent] {
        let isDown = touches.contains { $0.id == slide.finger }
        let hasPartner = slide.partner.map { partner in touches.contains { $0.id == partner } }
        guard isDown, hasPartner != false, landed.isEmpty, allowsSlide(keys), let finger = fingers[slide.finger] else {
            if !isDown { fingers[slide.finger] = nil }
            phase = isDown || hasPartner == true || !landed.isEmpty ? .ignoring : .idle
            return [.slideEnded(slide.control)]
        }
        return advance(slide, to: finger.point, keys: keys)
    }

    private mutating func advance(_ current: Slide, to point: Point, keys: HeldKeys) -> [EdgeEvent] {
        var slide = current
        let place = along(slide.edge, point)
        guard place != slide.last else { return [] }
        slide.remainder += place - slide.last
        slide.last = place

        var events: [EdgeEvent] = []
        switch slide.control {
        case .volume, .brightness, .keyLight:
            let isFine = config.alwaysFine || (config.fineControl && keys.isSuperset(of: [.shift, .option]))
            let stepTravel = pad.height / Tuning.stepsPerHeight / config.sensitivity / (isFine ? 4 : 1)
            while abs(slide.remainder) >= stepTravel {
                let isUp = slide.remainder > 0
                events.append(.step(slide.control, isUp ? .up : .down, fine: isFine))
                slide.remainder -= isUp ? stepTravel : -stepTravel
            }
        case .media:
            let travel = place - slide.origin
            if config.mediaSlide == .seek {
                events.append(.scrubbed(offset: travel / pad.width))
            } else if !slide.hasSkipped, abs(travel) >= Tuning.skipTravel {
                events.append(.skip(travel > 0 ? .next : .previous))
                slide.hasSkipped = true
            }
        }
        phase = .sliding(slide)
        return events
    }

    // MARK: - Taps

    private mutating func tap(_ finger: Finger, keys: HeldKeys, at time: TimeInterval) -> [EdgeEvent] {
        let zone = zone(at: finger.start)
        if let corner = zone.corner {
            return [.cornerTap(corner, count: tapCount(on: .corner(corner), at: time))]
        }
        // With "Tap to click", thumbs and pointing fingers click down here too. Leave those alone.
        guard let cap = zone.cap, config.control(for: cap) == .media, config.usesMediaButtons,
              allowsSlide(keys), fingers.isEmpty,
              finger.startTime - lastPointing > Tuning.pointingPause
        else { return [] }

        let third = finger.start.x / pad.width * 3
        if third < 1 { return [.mediaTap(.previous)] }
        if third > 2 { return [.mediaTap(.next)] }
        guard config.doubleTapToPlay else { return [.mediaTap(.playPause)] }
        return tapCount(on: .play, at: time) == 2 ? [.mediaTap(.playPause)] : []
    }

    /// 1 for a first tap, 2 when it follows another on the same target closely enough.
    private mutating func tapCount(on target: Tap.Target, at time: TimeInterval) -> Int {
        if let lastTap, lastTap.target == target, time - lastTap.time <= Tuning.doubleTapGap + Tuning.tapTime {
            self.lastTap = nil
            return 2
        }
        lastTap = Tap(target: target, time: time)
        return 1
    }

    // MARK: - Zones

    private struct Zone {
        var side: Edge?
        var cap: Edge?
        var corner: Corner?
    }

    private func isUsable(_ zone: Zone) -> Bool {
        zone.side != nil || zone.cap != nil || zone.corner != nil
    }

    /// The edges and corner that are switched on at a point.
    private func zone(at point: Point) -> Zone {
        var zone = Zone()
        let reach = config.edgeWidth

        if point.y <= pad.height * config.activeArea {
            if point.x <= reach, config.isUsed(.left) { zone.side = .left }
            if point.x >= pad.width - reach, config.isUsed(.right) { zone.side = .right }
        }
        guard pad.kind == .trackpad else { return zone }

        if point.y >= pad.height - reach, config.isUsed(.top) { zone.cap = .top }
        if point.y <= reach, config.isUsed(.bottom) { zone.cap = .bottom }

        // Corners are a little deeper than the edges: a fingertip can't get closer to both rims.
        let depth = max(reach * 1.4, 12)
        let isLeft = point.x <= depth, isRight = point.x >= pad.width - depth
        let isBottom = point.y <= depth, isTop = point.y >= pad.height - depth
        let corner: Corner? = switch (isLeft, isRight, isTop, isBottom) {
        case (true, _, true, _): .topLeft
        case (_, true, true, _): .topRight
        case (true, _, _, true): .bottomLeft
        case (_, true, _, true): .bottomRight
        default: nil
        }
        if let corner, config.corners.contains(corner) { zone.corner = corner }
        return zone
    }

    /// The edge a movement follows. In a corner, where two edges meet, the direction decides.
    private func edge(from start: Point, dx: Double, dy: Double) -> Edge? {
        let zone = zone(at: start)
        if abs(dy) >= abs(dx) * Tuning.slideDominance { return zone.side }
        if abs(dx) >= abs(dy) * Tuning.slideDominance { return zone.cap.flatMap { config.slides($0) ? $0 : nil } }
        return nil
    }

    private func allowsSlide(_ keys: HeldKeys) -> Bool {
        !config.requiresModifier || !keys.isDisjoint(with: [.function, .option])
    }

    private func along(_ edge: Edge, _ point: Point) -> Double {
        switch edge {
        case .left, .right: point.y
        case .top, .bottom: point.x
        }
    }
}
