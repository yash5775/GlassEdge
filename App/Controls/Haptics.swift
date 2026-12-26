import Foundation

/// Lets the trackpad tick under the finger.
nonisolated final class Haptics: @unchecked Sendable {
    enum Strength: String, Codable, CaseIterable {
        case off, light, medium, strong

        /// Number of a tap in Apple's own haptic catalogue.
        fileprivate var actuation: Int32? {
            switch self {
            case .off: nil
            case .light: 3
            case .medium: 4
            case .strong: 6
            }
        }
    }

    /// A tick takes a few milliseconds, too long for the main thread. This queue guards everything below.
    private let queue = DispatchQueue(label: "Haptics", qos: .userInteractive)
    private var actuator: AnyObject?
    private var device: UInt64 = 0
    private var lastTick: TimeInterval = 0

    /// - Parameter device: The trackpad to tick. One without haptics stays silent.
    func tick(_ strength: Strength, on device: UInt64) {
        guard let actuation = strength.actuation else { return }
        queue.async { [self] in
            // Ticks closer together than this only blur into a buzz.
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastTick >= 0.016 else { return }
            lastTick = now

            if device != self.device || actuator == nil { open(device) }
            if !actuate(actuation) {
                // The connection doesn't survive sleep.
                open(device)
                _ = actuate(actuation)
            }
        }
    }

    private func open(_ device: UInt64) {
        self.device = device
        actuator = Self.create?(device)?.takeRetainedValue()
        if let actuator { _ = Self.openActuator?(actuator) }
    }

    private func actuate(_ actuation: Int32) -> Bool {
        guard let actuator else { return true }
        // The last two numbers run from 0 to 2: full strength, without the audible part of the tap.
        return Self.actuateActuator?(actuator, actuation, 0, 1, 0) == 0
    }

    private static let create = MultitouchDevice.framework.function(
        "MTActuatorCreateFromDeviceID", as: (@convention(c) (UInt64) -> Unmanaged<AnyObject>?).self)
    private static let openActuator = MultitouchDevice.framework.function(
        "MTActuatorOpen", as: (@convention(c) (AnyObject) -> Int32).self)
    private static let actuateActuator = MultitouchDevice.framework.function(
        "MTActuatorActuate", as: (@convention(c) (AnyObject, Int32, UInt32, Float, Float) -> Int32).self)
}
