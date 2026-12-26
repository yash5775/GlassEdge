import CoreGraphics
import EdgeKit
import Foundation
import IOKit
import os

/// Changes the brightness of external monitors over the display cable, with DDC/CI.
///
/// Only Macs with Apple silicon offer the connection this needs.
nonisolated final class MonitorBrightness: Sendable {
    private struct Monitor: @unchecked Sendable {
        let service: CFTypeRef
        let maximum: Double
        var level: Double
    }

    private struct State {
        /// `nil` for a display that doesn't answer.
        var monitors: [CGDirectDisplayID: Monitor?] = [:]
        /// Changes that haven't been sent yet. Monitors are slower than fingers.
        var pending: [CGDirectDisplayID: Double] = [:]
    }

    private let queue = DispatchQueue(label: "Monitor brightness", qos: .userInitiated)
    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    /// 0…1. `nil` until the monitor has answered once.
    func level(of display: CGDirectDisplayID) -> Double? {
        state.withLock { $0.monitors[display]??.level }
    }

    /// Forgets which displays answered. Call when displays are connected or disconnected.
    func reset() {
        state.withLock { $0 = State() }
    }

    /// - Parameter fallback: Called when the monitor can't be reached this way.
    func change(_ display: CGDirectDisplayID, by change: Double, fallback: @escaping @MainActor () -> Void) {
        let isScheduled = state.withLock { state in
            let isScheduled = state.pending[display] != nil
            state.pending[display, default: 0] += change
            return isScheduled
        }
        guard !isScheduled else { return }

        queue.async { [self] in
            if state.withLock({ $0.monitors[display] == nil }) {
                let monitor = Self.find(display)
                state.withLock { $0.monitors[display] = .some(monitor) }
            }
            let change = state.withLock { $0.pending.removeValue(forKey: display) } ?? 0
            guard var monitor = state.withLock({ $0.monitors[display] ?? nil }) else {
                DispatchQueue.main.async(execute: fallback)
                return
            }
            monitor.level = min(max(monitor.level + change, 0), 1)
            Self.write(DDC.set(DDC.brightness, to: UInt16((monitor.level * monitor.maximum).rounded())), to: monitor.service)
            state.withLock { [monitor] in $0.monitors[display] = monitor }
        }
    }

    // MARK: - DDC/CI

    private static func find(_ display: CGDirectDisplayID) -> Monitor? {
        guard let service = service(for: display), let value = readBrightness(from: service) else { return nil }
        let maximum = Double(value.maximum)
        return Monitor(service: service, maximum: maximum, level: Double(value.current) / maximum)
    }

    private static func readBrightness(from service: CFTypeRef) -> (current: UInt16, maximum: UInt16)? {
        // Monitors miss a request now and then.
        for _ in 0..<4 {
            write(DDC.get(DDC.brightness), to: service)
            usleep(50_000)
            var reply = [UInt8](repeating: 0, count: DDC.replyLength)
            if readI2C?(service, DDC.chip, 0, &reply, UInt32(reply.count)) == 0,
               let value = DDC.value(in: reply, for: DDC.brightness) { return value }
            usleep(20_000)
        }
        return nil
    }

    private static func write(_ message: [UInt8], to service: CFTypeRef) {
        var message = message
        for _ in 0..<2 {
            usleep(10_000)
            _ = writeI2C?(service, DDC.chip, DDC.host, &message, UInt32(message.count))
        }
    }

    // MARK: - Finding the cable

    /// The registry lists the connection to a monitor right after the display it belongs to.
    private static func service(for display: CGDirectDisplayID) -> CFTypeRef? {
        guard let createService else { return nil }
        var iterator: io_iterator_t = 0
        guard IORegistryEntryCreateIterator(
            IORegistryGetRootEntry(kIOMainPortDefault), kIOServicePlane,
            IOOptionBits(kIORegistryIterateRecursively), &iterator
        ) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var isMatch = false
        var candidates: [CFTypeRef] = []
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            if IOObjectConformsTo(entry, "IOMobileFramebuffer") != 0 {
                isMatch = matches(entry, display)
            } else if IOObjectConformsTo(entry, "DCPAVServiceProxy") != 0,
                      property("Location", of: entry) as? String == "External",
                      let service = createService(kCFAllocatorDefault, entry)?.takeRetainedValue() {
                if isMatch { return service }
                candidates.append(service)
            }
        }
        // With a single monitor there is nothing to mix up.
        return candidates.count == 1 ? candidates[0] : nil
    }

    private static func matches(_ entry: io_registry_entry_t, _ display: CGDirectDisplayID) -> Bool {
        guard let attributes = property("DisplayAttributes", of: entry) as? [String: Any],
              let product = attributes["ProductAttributes"] as? [String: Any]
        else { return false }
        return product["LegacyManufacturerID"] as? UInt32 == CGDisplayVendorNumber(display)
            && product["ProductID"] as? UInt32 == CGDisplayModelNumber(display)
            && product["SerialNumber"] as? UInt32 ?? 0 == CGDisplaySerialNumber(display)
    }

    private static func property(_ name: String, of entry: io_registry_entry_t) -> Any? {
        IORegistryEntryCreateCFProperty(entry, name as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    private typealias Transfer = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    private static let ioKit = PrivateFramework(path: "/System/Library/Frameworks/IOKit.framework/IOKit")
    private static let createService = ioKit.function(
        "IOAVServiceCreateWithService",
        as: (@convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?).self)
    private static let readI2C = ioKit.function("IOAVServiceReadI2C", as: Transfer.self)
    private static let writeI2C = ioKit.function("IOAVServiceWriteI2C", as: Transfer.self)
}
