import AudioToolbox
import CoreAudio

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

nonisolated extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}
