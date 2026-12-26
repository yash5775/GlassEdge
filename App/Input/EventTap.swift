import CoreGraphics
import Foundation

/// Sees input events of a few types before any app does, and can drop them. Needs the Accessibility
/// permission.
nonisolated final class EventTap: @unchecked Sendable {
    /// Returns `false` to drop an event. Runs on a thread of its own, so a busy main thread never
    /// holds up the pointer.
    typealias Filter = @Sendable (CGEventType, CGEvent) -> Bool

    private let keeps: Filter
    private var port: CFMachPort?

    init?(for types: [CGEventType], isEnabled: Bool = true, keeps: @escaping Filter) {
        self.keeps = keeps
        port = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: types.reduce(0) { $0 | CGEventMask(1) << $1.rawValue },
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let tap = Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue()
                return tap.handle(type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let port else { return nil }
        CGEvent.tapEnable(tap: port, enable: isEnabled)
        CFRunLoopAddSource(Self.runLoop, CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
    }

    var isEnabled: Bool {
        get { port.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }
        set { if let port { CGEvent.tapEnable(tap: port, enable: newValue) } }
    }

    /// Has to be called before the tap is let go. Waits for an event that is being handled.
    func invalidate() {
        let done = DispatchSemaphore(value: 0)
        CFRunLoopPerformBlock(Self.runLoop, CFRunLoopMode.commonModes.rawValue) {
            if let port = self.port { CFMachPortInvalidate(port) }
            self.port = nil
            done.signal()
        }
        CFRunLoopWakeUp(Self.runLoop)
        done.wait()
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        // macOS switches a tap off when it was too slow once.
        if type == .tapDisabledByTimeout {
            isEnabled = true
            return true
        }
        return type == .tapDisabledByUserInput || keeps(type, event)
    }

    private nonisolated(unsafe) static let runLoop: CFRunLoop = {
        nonisolated(unsafe) var runLoop: CFRunLoop!
        let isReady = DispatchSemaphore(value: 0)
        let thread = Thread {
            runLoop = CFRunLoopGetCurrent()
            RunLoop.current.add(NSMachPort(), forMode: .common)  // a run loop without a source ends at once
            isReady.signal()
            while true { CFRunLoopRun() }
        }
        thread.name = "Event taps"
        thread.qualityOfService = .userInteractive
        thread.start()
        isReady.wait()
        return runLoop
    }()
}
