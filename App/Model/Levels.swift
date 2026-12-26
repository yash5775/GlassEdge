import CoreGraphics
import EdgeKit
import Foundation

/// How loud and how bright things are right now, as macOS reports it.
final class Levels: ObservableObject {
    /// 0…1, or `nil` when there is nothing to control.
    @Published private(set) var volume: Double?
    @Published private(set) var isMuted = false
    @Published private(set) var brightness: Double?
    @Published private(set) var keyLight: Double?

    let keyboardLight = KeyboardLight()
    let monitors = MonitorBrightness()

    init() { refresh() }

    subscript(control: EdgeControl) -> Double? {
        switch control {
        case .volume: volume
        case .brightness: brightness
        case .keyLight: keyLight
        case .media: nil
        }
    }

    func refresh() {
        let output = AudioDevice.output
        let display = Display.underPointer?.id ?? CGMainDisplayID()
        set(\.volume, output?.volume)
        set(\.isMuted, output?.isMuted ?? false)
        set(\.brightness, DisplayBrightness.level(of: display) ?? monitors.level(of: display)
            ?? DisplayBrightness.level(of: CGMainDisplayID()))
        set(\.keyLight, keyboardLight?.level)
    }

    /// Reading happens often, so views only hear about real changes.
    private func set<T: Equatable>(_ level: ReferenceWritableKeyPath<Levels, T>, _ value: T) {
        if self[keyPath: level] != value { self[keyPath: level] = value }
    }
}
