import AppKit

/// Holds the lyrics on the display with the notch, or on every display.
final class Island {
    /// Called with the time in the song where a line starts that was clicked.
    var onSeek: ((Double) -> Void)?

    /// Called with the places that windows should stay away from, because the words are there.
    var onRoom: (([WindowRoom.Strip]) -> Void)?

    var isOnEveryDisplay = false {
        didSet { if isOnEveryDisplay != oldValue, scene != nil { arrange() } }
    }

    /// Whether windows should make room for the words.
    var makesRoom = true {
        didSet { if makesRoom != oldValue { makeRoom() } }
    }

    /// Whether the words are put away. That's true for every display, and for the next songs too, until someone
    /// clicks the notch.
    var isTucked = false {
        didSet {
            guard isTucked != oldValue else { return }
            panels.values.forEach { $0.show(shown) }
            makeRoom()
        }
    }

    /// The song that is playing. It's only shown once its words are known.
    var scene: LyricsScene? {
        didSet {
            guard scene != oldValue else { return }
            if oldValue == nil { arrange() }
            panels.values.forEach { $0.show(shown) }
            if scene?.lyrics != oldValue?.lyrics || scene?.size != oldValue?.size { makeRoom() }
        }
    }

    private var shown: LyricsScene? {
        guard var shown = scene, shown.lyrics != nil else { return nil }
        shown.isTucked = isTucked
        return shown
    }

    private var panels: [CGDirectDisplayID: IslandPanel] = [:]
    private var leaving: Task<Void, Never>?

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { if self?.scene != nil { self?.arrange() } } }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.panels.values.forEach { $0.leaveFullScreenAlone() } } }
    }

    /// Makes sure there is a panel on each display that should have one.
    private func arrange() {
        let screens = NSScreen.screens
        let chosen = isOnEveryDisplay ? screens : [screens.first { $0.notch != nil } ?? screens.first].compactMap(\.self)
        var kept: [CGDirectDisplayID: IslandPanel] = [:]
        for screen in chosen {
            let panel = panels[screen.id].flatMap { $0.fits(screen) ? $0 : nil } ?? IslandPanel(on: screen)
            panel.view.onSeek = { [weak self] in self?.onSeek?($0) }
            panel.view.onTuck = { [weak self] in self?.isTucked = $0 }
            panel.place(on: screen)
            panel.leaveFullScreenAlone()
            panel.show(shown)
            kept[screen.id] = panel
        }
        for (id, panel) in panels where kept[id] !== panel { panel.orderOut(nil) }
        panels = kept
        makeRoom()
    }

    /// Asks windows to make room for as long as a song with words plays. Not only while someone sings, or they
    /// would move again and again.
    private func makeRoom() {
        leaving?.cancel()
        guard makesRoom, !isTucked else {
            onRoom?([])
            return
        }
        guard shown == nil else {
            onRoom?(panels.values.map(\.strip).sorted { $0.frame.minX < $1.frame.minX })
            return
        }
        // The next song may have words too.
        leaving = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { onRoom?([]) }
        }
    }
}

/// A clear window at the top of a display. Only the island in it can be seen and clicked.
private final class IslandPanel: NSPanel {
    let view: IslandView
    private let notch: CGSize?
    private let scale: CGFloat
    private var hiding: Task<Void, Never>?

    init(on screen: NSScreen) {
        notch = screen.notch?.size
        scale = screen.backingScaleFactor
        view = IslandView(notch: notch, scale: scale)
        super.init(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Above the menu bar, and below open menus.
        level = NSWindow.Level(NSWindow.Level.mainMenu.rawValue + 2)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = view
    }

    override var canBecomeKey: Bool { false }

    /// macOS would push it below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    func fits(_ screen: NSScreen) -> Bool {
        notch == screen.notch?.size && scale == screen.backingScaleFactor
    }

    /// Where the words are, with a little space below them.
    var strip: WindowRoom.Strip {
        let size = view.wordsSize
        let place = NSRect(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 4, width: size.width, height: size.height + 4)
        return WindowRoom.Strip(frame: Display.flip(place), area: Display.flip(screen?.visibleFrame ?? frame))
    }

    func place(on screen: NSScreen) {
        // Without a notch, it floats a little below the menu bar.
        let top = notch == nil ? screen.visibleFrame.maxY - 8 : screen.frame.maxY
        let middle = screen.notch?.midX ?? screen.frame.midX
        setFrame(
            NSRect(x: middle - view.frame.width / 2, y: top - view.frame.height, width: view.frame.width, height: view.frame.height),
            display: true
        )
    }

    /// Films and games are left alone.
    func leaveFullScreenAlone() {
        let opacity: CGFloat = screen.map { Space.isFullScreen(on: $0.id) } == true ? 0 : 1
        guard alphaValue != opacity else { return }
        guard isVisible else {
            alphaValue = opacity
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            animator().alphaValue = opacity
        }
    }

    func show(_ scene: LyricsScene?) {
        hiding?.cancel()
        if scene != nil {
            orderFrontRegardless()
            Space.keepInPlace(self)
        }
        view.show(scene)
        guard scene == nil, isVisible else { return }
        // It shrinks back into the notch first.
        hiding = Task {
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { orderOut(nil) }
        }
    }
}

/// The spaces that people swipe through, and one above them that stays where it is.
private enum Space {
    private static let skyLight = PrivateFramework("SkyLight")
    private static let connection = skyLight.function("SLSMainConnectionID", as: (@convention(c) () -> Int32).self)
    private static let list = skyLight.function(
        "SLSCopyManagedDisplaySpaces", as: (@convention(c) (Int32) -> Unmanaged<CFArray>?).self
    )
    private static let add = skyLight.function(
        "SLSAddWindowsToSpaces", as: (@convention(c) (Int32, CFArray, CFArray) -> Void).self
    )

    /// Swiping to an app that fills the screen moves the desktop away with every window on it, even those that are
    /// on all spaces. The island would slide out from behind the camera and look like a second notch.
    static func keepInPlace(_ window: NSWindow) {
        // Up there it's on apps that fill the screen too, and has to know when to hide.
        guard let connection, list != nil, let add, let fixed else { return }
        add(connection(), [window.windowNumber] as CFArray, [fixed] as CFArray)
    }

    /// At the level of the others, so that menus still open above the island.
    private static let fixed: UInt64? = {
        guard let connection,
              let create = skyLight.function(
                  "SLSSpaceCreate", as: (@convention(c) (Int32, Int32, CFDictionary?) -> UInt64).self
              ),
              let setLevel = skyLight.function(
                  "SLSSpaceSetAbsoluteLevel", as: (@convention(c) (Int32, UInt64, Int32) -> Int32).self
              ),
              let show = skyLight.function("SLSShowSpaces", as: (@convention(c) (Int32, CFArray) -> Void).self)
        else { return nil }
        let space = create(connection(), 1, nil)
        guard space != 0 else { return nil }
        _ = setLevel(connection(), space, 0)
        show(connection(), [space] as CFArray)
        return space
    }()

    /// Whether an app fills the screen there. macOS tells when the space changes, but not what kind it is.
    static func isFullScreen(on display: CGDirectDisplayID) -> Bool {
        guard let connection, let displays = list?(connection())?.takeRetainedValue() as? [[String: Any]] else { return false }
        let id = CGDisplayCreateUUIDFromDisplayID(display).map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String }
        // There is only one entry, with another name, when all displays share their spaces.
        let entry = displays.first { $0["Display Identifier"] as? String == id } ?? displays.first
        return (entry?["Current Space"] as? [String: Any])?["type"] as? Int == 4
    }
}

private extension NSScreen {
    var id: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }

    /// The part of the display the camera takes away.
    var notch: CGRect? {
        guard safeAreaInsets.top > 0, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea else { return nil }
        return CGRect(x: left.maxX, y: frame.maxY - safeAreaInsets.top, width: right.minX - left.maxX, height: safeAreaInsets.top)
    }
}
