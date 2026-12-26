import CMultitouch
import EdgeKit
import Foundation

/// A trackpad or Magic Mouse, as macOS's private MultitouchSupport framework knows it.
nonisolated struct MultitouchDevice: @unchecked Sendable {
    typealias Reference = UnsafeMutableRawPointer

    let id: UInt64
    let pad: Pad
    private let object: AnyObject

    /// Identifies the device in the frame callback.
    var reference: Reference { Unmanaged.passUnretained(object).toOpaque() }

    static func all() -> [MultitouchDevice] {
        let objects = createList?().takeRetainedValue() as? [AnyObject] ?? []
        return objects.compactMap(MultitouchDevice.init)
    }

    private init?(_ object: AnyObject) {
        self.object = object
        let reference = Unmanaged.passUnretained(object).toOpaque()

        var width: Int32 = 0, height: Int32 = 0  // hundredths of a millimetre
        guard Self.getSize?(reference, &width, &height) == 0, width > 0, height > 0 else { return nil }
        var family: Int32 = 0, id: UInt64 = 0
        _ = Self.getFamily?(reference, &family)
        _ = Self.getID?(reference, &id)

        // The Magic Mouse families. A surface taller than it is wide is a mouse too.
        let isMouse = family == 112 || family == 113 || height > width
        self.id = id
        pad = Pad(kind: isMouse ? .mouse : .trackpad, width: Double(width) / 100, height: Double(height) / 100)
    }

    func start(_ callback: MTFrameCallback) {
        Self.register?(reference, callback)
        _ = Self.startDevice?(reference, 0)
    }

    func stop(_ callback: MTFrameCallback) {
        Self.unregister?(reference, callback)
        _ = Self.stopDevice?(reference)
    }

    static let framework = PrivateFramework("MultitouchSupport")
    private static let createList = framework.function(
        "MTDeviceCreateList", as: (@convention(c) () -> Unmanaged<CFArray>).self)
    private static let getSize = framework.function(
        "MTDeviceGetSensorSurfaceDimensions",
        as: (@convention(c) (Reference, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32).self)
    private static let getFamily = framework.function(
        "MTDeviceGetFamilyID", as: (@convention(c) (Reference, UnsafeMutablePointer<Int32>) -> Int32).self)
    private static let getID = framework.function(
        "MTDeviceGetDeviceID", as: (@convention(c) (Reference, UnsafeMutablePointer<UInt64>) -> Int32).self)
    private static let register = framework.function(
        "MTRegisterContactFrameCallback", as: (@convention(c) (Reference, MTFrameCallback) -> Void).self)
    private static let unregister = framework.function(
        "MTUnregisterContactFrameCallback", as: (@convention(c) (Reference, MTFrameCallback) -> Void).self)
    private static let startDevice = framework.function(
        "MTDeviceStart", as: (@convention(c) (Reference, Int32) -> Int32).self)
    private static let stopDevice = framework.function(
        "MTDeviceStop", as: (@convention(c) (Reference) -> Int32).self)
}
