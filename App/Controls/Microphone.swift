import Combine

/// Mutes the microphone for every app at once.
final class Microphone: ObservableObject {
    /// Microphones without a mute switch are turned all the way down. This is where they were before.
    private var oldVolume: Double?
    @Published private var isOn = true

    init() { refresh() }

    var isMuted: Bool {
        get { !isOn }
        set {
            guard let device = AudioDevice.input else { return }
            if device.isMuted != nil {
                device.isMuted = newValue
            } else if newValue {
                oldVolume = device.volume
                device.volume = 0
            } else {
                device.volume = oldVolume ?? 0.5
            }
            refresh()
        }
    }

    func refresh() {
        let device = AudioDevice.input
        isOn = !(device?.isMuted ?? (device?.volume == 0))
    }
}
