import Foundation

/// The light behind a MacBook's keys, through macOS's private CoreBrightness framework.
final class KeyboardLight {
    private let client: any KeyboardBrightnessClient
    private let keyboard: UInt64

    /// `nil` on a Mac without a lit keyboard.
    init?() {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)
        guard let type = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let object = type.init()
        let list = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard object.responds(to: list), object.responds(to: #selector(KeyboardBrightnessClient.brightness)),
              let keyboards = object.perform(list)?.takeRetainedValue() as? [NSNumber], let keyboard = keyboards.first
        else { return nil }
        client = unsafeBitCast(object, to: (any KeyboardBrightnessClient).self)
        self.keyboard = keyboard.uint64Value
    }

    var level: Double {
        get { Double(client.brightness(ofKeyboard: keyboard)) }
        set { _ = client.setBrightness(Float(newValue), ofKeyboard: keyboard) }
    }

    /// In a bright room macOS keeps the light off, whatever the level.
    var isSuppressed: Bool { client.isBacklightSuppressed(onKeyboard: keyboard) }
}

@objc private protocol KeyboardBrightnessClient {
    @objc(brightnessForKeyboard:) func brightness(ofKeyboard id: UInt64) -> Float
    @objc(setBrightness:forKeyboard:) func setBrightness(_ brightness: Float, ofKeyboard id: UInt64) -> Bool
    @objc(isBacklightSuppressedOnKeyboard:) func isBacklightSuppressed(onKeyboard id: UInt64) -> Bool
}
