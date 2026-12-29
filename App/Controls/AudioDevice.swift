import AppKit
import AudioToolbox
import CoreAudio
import EdgeKit

/// The speakers or the microphone in use.
nonisolated struct AudioDevice {
    let id: AudioObjectID
    private let scope: AudioObjectPropertyScope

    static var output: AudioDevice? {
        AudioDevice(kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioDevicePropertyScopeOutput)
    }

    static var input: AudioDevice? {
        AudioDevice(kAudioHardwarePropertyDefaultInputDevice, scope: kAudioDevicePropertyScopeInput)
    }

    private init?(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope) {
        var device = AudioObjectID(kAudioObjectUnknown)
        var address = AudioObjectPropertyAddress(selector)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != kAudioObjectUnknown
        else { return nil }
        id = device
        self.scope = scope
    }

    /// The volume shown in the menu bar, 0…1.
    var volume: Double? {
        get {
            var volume: Float32 = 0
            return read(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, into: &volume) ? Double(volume) : nil
        }
        nonmutating set {
            if let newValue { _ = write(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(newValue)) }
        }
    }

    /// `nil` for a device without a mute switch.
    var isMuted: Bool? {
        get {
            var isMuted: UInt32 = 0
            return read(kAudioDevicePropertyMute, into: &isMuted) ? isMuted != 0 : nil
        }
        nonmutating set {
            if let newValue { _ = write(kAudioDevicePropertyMute, UInt32(newValue ? 1 : 0)) }
        }
    }

    /// Whether any program is playing sound on it.
    var isRunning: Bool {
        var isRunning: UInt32 = 0
        var address = AudioObjectPropertyAddress(kAudioDevicePropertyDeviceIsRunningSomewhere)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &isRunning) == noErr && isRunning != 0
    }

    private func read<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, into value: inout T) -> Bool {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectHasProperty(id, &address)
            && AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr
    }

    private func write<T: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ value: T) -> Bool {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var value = value
        return AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value) == noErr
    }
}

/// The programs that can be heard right now.
nonisolated enum AudioSource {
    struct App {
        let process: pid_t
        let bundle: String
        var isAudible = true

        /// Also tells which app a helper of Safari plays for.
        var player: MediaPlayer {
            var player = MediaPlayer(process: process, bundle: bundle)
            if player.isSafari, let app = AudioSource.responsible?(process) {
                player.app = NSRunningApplication(processIdentifier: app)?.bundleIdentifier
            }
            return player
        }
    }

    private static let responsible = PrivateFramework(path: "/usr/lib/libSystem.B.dylib").function(
        "responsibility_get_pid_responsible_for_pid", as: (@convention(c) (pid_t) -> pid_t).self)

    /// Whether macOS tells what can be heard.
    static var isKnown: Bool { if #available(macOS 14.2, *) { true } else { false } }

    /// The programs that can be heard, and the ones that play websites in Safari even when they're silent. A
    /// paused video would go unnoticed otherwise. Always empty before macOS 14.2, which doesn't tell.
    static var players: [App] {
        guard #available(macOS 14.2, *) else { return [] }
        return objects.compactMap { object in
            var isAudible: UInt32 = 0
            var process: pid_t = 0
            guard read(kAudioProcessPropertyIsRunningOutput, of: object, into: &isAudible),
                  read(kAudioProcessPropertyPID, of: object, into: &process)
            else { return nil }
            if isAudible != 0 { return owner(of: process, object) }
            let bundle = bundle(of: object)
            return bundle.hasPrefix("com.apple.WebKit") ? App(process: process, bundle: bundle, isAudible: false) : nil
        }
    }

    /// Every program that uses sound, as CoreAudio knows it.
    @available(macOS 14.2, *)
    static var objects: [AudioObjectID] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyProcessObjectList)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &objects) == noErr else { return [] }
        return objects
    }

    /// Browsers like Chrome play sound in a helper that they start themselves. macOS knows the browser as the
    /// player then. Safari's helper is started by macOS, and is the player itself.
    @available(macOS 14.2, *)
    private static func owner(of process: pid_t, _ object: AudioObjectID) -> App? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        if proc_pidinfo(process, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_ppid > 1,
           let parent = NSRunningApplication(processIdentifier: pid_t(info.pbi_ppid)),
           let bundle = parent.bundleIdentifier {
            return App(process: parent.processIdentifier, bundle: bundle)
        }
        let bundle = bundle(of: object)
        return bundle.isEmpty ? nil : App(process: process, bundle: bundle)
    }

    @available(macOS 14.2, *)
    private static func bundle(of object: AudioObjectID) -> String {
        var bundle: Unmanaged<CFString>?
        guard read(kAudioProcessPropertyBundleID, of: object, into: &bundle), let bundle else { return "" }
        return bundle.takeRetainedValue() as String
    }

    private static func read<T: BitwiseCopyable>(
        _ selector: AudioObjectPropertySelector, of object: AudioObjectID, into value: inout T
    ) -> Bool {
        var address = AudioObjectPropertyAddress(selector)
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr
    }
}

nonisolated extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}

extension AudioObjectID {
    /// Calls `action` whenever a property changes.
    func observe(_ selector: AudioObjectPropertySelector, _ action: @escaping () -> Void) {
        var address = AudioObjectPropertyAddress(selector)
        AudioObjectAddPropertyListenerBlock(self, &address, .main) { _, _ in MainActor.assumeIsolated(action) }
    }
}
