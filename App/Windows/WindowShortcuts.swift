import Carbon.HIToolbox
import EdgeKit

/// Keyboard shortcuts that place the frontmost window. All of them use Control and Option.
final class WindowShortcuts {
    enum Command {
        case place(WindowTarget)
        case putBack
    }

    var isEnabled = false {
        didSet { if isEnabled != oldValue { isEnabled ? register() : unregister() } }
    }

    private static let commands: [(key: Int, command: Command)] = [
        (kVK_LeftArrow, .place(.leftHalf)), (kVK_RightArrow, .place(.rightHalf)),
        (kVK_UpArrow, .place(.topHalf)), (kVK_DownArrow, .place(.bottomHalf)),
        (kVK_ANSI_U, .place(.topLeft)), (kVK_ANSI_I, .place(.topRight)),
        (kVK_ANSI_J, .place(.bottomLeft)), (kVK_ANSI_K, .place(.bottomRight)),
        (kVK_ANSI_D, .place(.leftThird)), (kVK_ANSI_F, .place(.centerThird)), (kVK_ANSI_G, .place(.rightThird)),
        (kVK_ANSI_E, .place(.leftTwoThirds)), (kVK_ANSI_T, .place(.rightTwoThirds)),
        (kVK_ANSI_C, .place(.center)), (kVK_Return, .place(.fill)), (kVK_Delete, .putBack),
    ]

    private let onPress: (Command) -> Void
    private var hotKeys: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?

    init(onPress: @escaping (Command) -> Void) {
        self.onPress = onPress
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
            var id = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                MemoryLayout<EventHotKeyID>.size, nil, &id
            )
            guard let context else { return OSStatus(eventNotHandledErr) }
            let shortcuts = Unmanaged<WindowShortcuts>.fromOpaque(context).takeUnretainedValue()
            let index = Int(id.id)
            MainActor.assumeIsolated { shortcuts.onPress(WindowShortcuts.commands[index].command) }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    private func register() {
        for (index, shortcut) in Self.commands.enumerated() {
            var hotKey: EventHotKeyRef?
            let id = EventHotKeyID(signature: 0x474C_4544 /* GLED */, id: UInt32(index))
            RegisterEventHotKey(
                UInt32(shortcut.key), UInt32(controlKey | optionKey), id, GetEventDispatcherTarget(), 0, &hotKey
            )
            if let hotKey { hotKeys.append(hotKey) }
        }
    }

    private func unregister() {
        hotKeys.forEach { UnregisterEventHotKey($0) }
        hotKeys = []
    }
}
