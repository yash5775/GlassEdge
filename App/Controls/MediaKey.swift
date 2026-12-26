import AppKit

/// The keys that change volume, brightness and the keyboard light.
///
/// GlassEdge only presses these keys and leaves the rest to macOS. That's what brings up the indicators
/// macOS draws itself, on every version of it.
enum MediaKey: Int {
    // The numbers are the NX_KEYTYPE constants from IOKit's ev_keymap.h.
    case volumeUp = 0
    case volumeDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case mute = 7
    case keyLightUp = 21
    case keyLightDown = 22

    /// - Parameter isFine: Moves by a quarter step, like holding Shift and Option on the keyboard.
    func press(isFine: Bool = false) {
        for isDown in [true, false] {
            // Modifier keys that happen to be held must not leak in: Option with a volume key would open
            // System Settings.
            let state = isDown ? 0xA : 0xB
            let modifiers = NSEvent.ModifierFlags(rawValue: UInt(state) << 8).union(isFine ? [.shift, .option] : [])
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
                subtype: 8 /* NX_SUBTYPE_AUX_CONTROL_BUTTONS */, data1: rawValue << 16 | state << 8, data2: -1
            )?.cgEvent
            event?.flags = CGEventFlags(rawValue: UInt64(modifiers.rawValue))
            event?.post(tap: .cghidEventTap)
        }
    }
}
