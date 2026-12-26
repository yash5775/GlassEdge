import AppKit
import EdgeKit
import SwiftUI

// Photographs the app's real views on nothing, so a mockup can put its own glass behind them.
typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
let capture = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"), to: Capture.self)
let out = CommandLine.arguments[1]

final class ActiveApp: NSApplication { override var isActive: Bool { true } }
final class KeyLooking: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    @objc func _hasActiveAppearance() -> Bool { true }
    @objc func _hasKeyAppearance() -> Bool { true }
    @objc func _hasActiveControls() -> Bool { true }
}

func shoot(_ name: String, dark: Bool, _ view: some View) async {
    let hosting = NSHostingView(rootView: AnyView(view.fixedSize(horizontal: false, vertical: true).environment(\.controlActiveState, .key)))
    let size = hosting.fittingSize
    let window = KeyLooking(contentRect: NSRect(x: -4000, y: 200, width: size.width, height: size.height), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = hosting
    window.orderFrontRegardless()
    try? await Task.sleep(nanoseconds: 450_000_000)
    if let image = capture(.null, 1 << 3, UInt32(window.windowNumber), 1 << 0 | 1 << 3)?.takeRetainedValue() {
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
        print(name, size, image.width, image.height)
    } else { print(name, "no image") }
    window.orderOut(nil)
}

let app = ActiveApp.shared
app.setActivationPolicy(.accessory)
Task { @MainActor in
    for dark in [CommandLine.arguments[2] == "dark"] {
        let suffix = dark ? "dark" : "light"
        let model = AppModel()
        model.settings = Settings()
        model.hasAccess = true
        model.isSetUp = true
        @MainActor func levels(_ volume: Double, _ brightness: Double, _ key: Double) {
            model.levels.volume = volume; model.levels.isMuted = false; model.levels.brightness = brightness; model.levels.keyLight = key
        }
        @MainActor func main(_ name: String, corners: Bool = false) async {
            let navigation = PanelNavigation()
            navigation.editsCorners = corners
            await shoot("\(name)-\(suffix)", dark: dark, MainView(model: model, navigation: navigation).frame(width: PanelView.width))
        }
        let map = model.touchMap
        @MainActor func finger(_ x: Double, _ y: Double) { map.fingers.touches = [Touch(id: 1, x: x, y: y)] }
        levels(0.56, 0.75, 0.5); await main("main")
        map.show(.slideBegan(.volume)); finger(0.95, 0.56); levels(0.64, 0.75, 0.5); await main("volume"); map.show(.slideEnded(.volume))
        map.show(.slideBegan(.brightness)); finger(0.05, 0.57); levels(0.56, 0.68, 0.5); await main("brightness"); map.show(.slideEnded(.brightness))
        map.show(.slideBegan(.keyLight)); finger(0.52, 0.93); levels(0.56, 0.75, 0.5); await main("key"); map.show(.slideEnded(.keyLight))
        map.show(.slideBegan(.media)); map.show(.skip(.next)); finger(0.62, 0.07); await main("media"); map.show(.slideEnded(.media))
        map.show(.cornerTap(.topRight, count: 2)); finger(0.95, 0.92); await main("corner")
        map.fingers.touches = []
        model.settings.corners = [.topRight: .mute, .topLeft: .missionControl, .bottomLeft: .screenshot, .bottomRight: .lockScreen]
        await main("editor", corners: true)
        model.settings.windowShortcuts = true
        await shoot("settings-\(suffix)", dark: dark, SettingsView(model: model) {}.frame(width: PanelView.width, height: 620))
        await shoot("settingsall-\(suffix)", dark: dark, SettingsView(model: model) {}.frame(width: PanelView.width, height: 2100))
    }
    exit(0)
}
app.run()
