import CMultitouch
import CoreGraphics
import EdgeKit
import Foundation
import os

/// Listens to every trackpad and Magic Mouse, and finds the edge gestures in their touches.
///
/// Touches arrive on a thread that belongs to MultitouchSupport and clicks on the event taps' thread,
/// so all state sits behind a lock. Results leave through `events` and `touches`.
nonisolated final class TouchInput: Sendable {
    /// The framework's callback carries no context, so there is one instance for the whole app.
    static let shared = TouchInput()

    /// What the edges did, in order.
    let events: AsyncStream<EdgeEvent>
    /// Where the fingers are, for drawing. Frames the interface is too slow for are skipped.
    let touches: AsyncStream<[Touch]>

    struct Options: Equatable {
        var edges = EdgeConfig()
        /// Whether slides and taps do anything.
        var isActive = false
        /// Whether `touches` is being watched.
        var sharesTouches = false
        var usesMouse = false
        /// Whether a tap on the media edge has something to control. If not, it stays a click.
        var hasMedia = false
    }

    private struct State {
        var options = Options()
        var devices: [MultitouchDevice] = []
        var recognizers: [MultitouchDevice.Reference: EdgeRecognizer] = [:]
        var fingerCounts: [MultitouchDevice.Reference: Int] = [:]
        var lastFrame: TimeInterval = 0
        var currentDevice: UInt64 = 0
        /// When a tap last did something. The click macOS makes of the same tap has to go.
        var lastUsedTap = -TimeInterval.infinity

        var isRunning: Bool { options.isActive || options.sharesTouches }
        var isWatching: Bool { recognizers.values.contains(where: \.isWatching) }
        var isSliding: Bool { recognizers.values.contains(where: \.isSliding) }
        var isTouched: Bool { fingerCounts.values.contains { $0 > 0 } }
    }

    private let state = OSAllocatedUnfairLock(uncheckedState: State())
    private let eventSink: AsyncStream<EdgeEvent>.Continuation
    private let touchSink: AsyncStream<[Touch]>.Continuation

    private init() {
        (events, eventSink) = AsyncStream.makeStream()
        (touches, touchSink) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    var isSliding: Bool { state.withLock(\.isSliding) }

    /// The device that was touched last.
    var currentDevice: UInt64 { state.withLock(\.currentDevice) }

    /// Its size, or a common one before anything was touched.
    var pad: Pad {
        state.withLockUnchecked { state in
            (state.devices.first { $0.id == state.currentDevice } ?? state.devices.first)?.pad
        } ?? Pad(kind: .trackpad, width: 122, height: 74)
    }

    // MARK: - Devices

    @MainActor func apply(_ options: Options) {
        let (old, isAttached) = state.withLock { state in
            let old = state.options
            state.options = options
            for key in state.recognizers.keys { state.recognizers[key]?.config = options.edges }
            return (old, !state.devices.isEmpty)
        }
        if old.isActive, !options.isActive { cancel() }

        let isRunning = options.isActive || options.sharesTouches
        if isRunning != isAttached || old.usesMouse != options.usesMouse { reattach() }
    }

    /// Starts over with the devices that are connected now. Needed after waking up, when devices stop
    /// reporting, and whenever one is connected or disconnected.
    @MainActor func reattach() {
        cancel()
        let options = state.withLock(\.options)
        let isRunning = options.isActive || options.sharesTouches
        let devices = isRunning
            ? MultitouchDevice.all().filter { $0.pad.kind == .trackpad || options.usesMouse } : []

        let old = state.withLockUnchecked { state in
            let old = state.devices
            state.devices = devices
            state.fingerCounts = [:]
            state.recognizers = Dictionary(uniqueKeysWithValues: devices.map {
                ($0.reference, EdgeRecognizer(pad: $0.pad, config: options.edges))
            })
            return old
        }
        old.forEach { $0.stop(receiveFrame) }
        // A last callback can still be on its way, so the old devices are let go a little later.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withExtendedLifetime(old) {} }
        devices.forEach { $0.start(receiveFrame) }
    }

    /// Ends whatever is going on, as if every finger had lifted.
    func cancel() {
        let events = state.withLock { state in
            state.recognizers.keys.flatMap { state.recognizers[$0]?.cancel() ?? [] }
        }
        events.forEach { eventSink.yield($0) }
    }

    /// Ends a slide whose device has gone silent, for example because it was switched off mid-slide.
    func cancelIfStale() {
        let isStale = state.withLock { $0.isSliding && ProcessInfo.processInfo.systemUptime - $0.lastFrame > 1 }
        if isStale { cancel() }
    }

    // MARK: - Touches

    fileprivate func receive(
        _ contacts: UnsafeBufferPointer<MTContact>, from device: MultitouchDevice.Reference, at time: TimeInterval
    ) {
        let touches = contacts.compactMap(Touch.init)
        let keys = HeldKeys.current
        let now = ProcessInfo.processInfo.systemUptime

        let (events, isShared) = state.withLockUnchecked { state -> ([EdgeEvent], Bool) in
            guard state.recognizers[device] != nil else { return ([], false) }
            state.lastFrame = now
            state.fingerCounts[device] = touches.count
            state.currentDevice = state.devices.first { $0.reference == device }?.id ?? 0
            guard state.options.isActive else { return ([], state.options.sharesTouches) }

            var events = state.recognizers[device]?.process(TouchFrame(time: time, touches: touches), keys: keys) ?? []
            if events.first == .edgeTouched, Self.isTyping {
                state.recognizers[device]?.disregard()
                events = []
            }
            if events.contains(where: { $0.usesTap(hasMedia: state.options.hasMedia) }) { state.lastUsedTap = now }
            return (events, state.options.sharesTouches)
        }
        events.forEach { eventSink.yield($0) }
        if isShared { touchSink.yield(touches) }
    }

    /// Palms brush the edges of the trackpad while someone types.
    private static var isTyping: Bool {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 0.5
    }

    // MARK: - Clicks

    /// Whether other apps should get to see a mouse button that just went down.
    ///
    /// With "Tap to click" on, macOS turns every tap into a click as well. A tap that GlassEdge used
    /// shouldn't also click on whatever is under the pointer.
    func keepsClick() -> Bool {
        // The click of a tap can get here just before the frame that shows the finger lifting. Clicks
        // are held up for that only while a finger rests on an edge, and never longer than a frame.
        for _ in 0..<6 where state.withLock(\.isWatching) { usleep(2_000) }

        return state.withLock { state in
            let now = ProcessInfo.processInfo.systemUptime
            if !state.isTouched, now - state.lastUsedTap < 0.35 { return false }
            for key in state.recognizers.keys { state.recognizers[key]?.disregard() }
            return true
        }
    }
}

private nonisolated let receiveFrame: MTFrameCallback = { device, contacts, count, time, _ in
    guard let device else { return 0 }
    let contacts = UnsafeBufferPointer(start: contacts, count: contacts == nil ? 0 : Int(count))
    TouchInput.shared.receive(contacts, from: device, at: time)
    return 0
}

nonisolated private extension Touch {
    /// `nil` for a contact that is hovering or has just lifted.
    init?(_ contact: MTContact) {
        guard contact.state == 3 || contact.state == 4 else { return nil }
        self.init(
            id: Int(contact.identifier),
            x: Double(contact.normalized.position.x),
            y: Double(contact.normalized.position.y),
            diameter: Double(contact.majorAxis)
        )
    }
}

nonisolated private extension EdgeEvent {
    /// Whether this came from a tap that has an effect.
    func usesTap(hasMedia: Bool) -> Bool {
        switch self {
        case .cornerTap: true
        case .mediaTap: hasMedia
        default: false
        }
    }
}

nonisolated private extension HeldKeys {
    static var current: HeldKeys {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        var keys: HeldKeys = []
        if flags.contains(.maskSecondaryFn) { keys.insert(.function) }
        if flags.contains(.maskAlternate) { keys.insert(.option) }
        if flags.contains(.maskShift) { keys.insert(.shift) }
        return keys
    }
}
