import AppKit

/// Holds the lyrics on the display with the notch, or on every display.
final class Island {
    /// Called with the time in the song where a line starts that was clicked.
    var onSeek: ((Double) -> Void)?

    var isOnEveryDisplay = false {
        didSet { if isOnEveryDisplay != oldValue, scene != nil { arrange() } }
    }

    /// The song that is playing. It's only shown once its words are known.
    var scene: LyricsScene? {
        didSet {
            guard scene != oldValue else { return }
            if oldValue == nil { arrange() }
            panels.values.forEach { $0.show(shown) }
        }
    }

    private var shown: LyricsScene? { scene?.lyrics == nil ? nil : scene }

    private var panels: [CGDirectDisplayID: IslandPanel] = [:]

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { if self?.scene != nil { self?.arrange() } } }
    }

    /// Makes sure there is a panel on each display that should have one.
    private func arrange() {
        let screens = NSScreen.screens
        let chosen = isOnEveryDisplay ? screens : [screens.first { $0.notch != nil } ?? screens.first].compactMap(\.self)
        var kept: [CGDirectDisplayID: IslandPanel] = [:]
        for screen in chosen {
            let panel = panels[screen.id].flatMap { $0.fits(screen) ? $0 : nil } ?? IslandPanel(on: screen)
            panel.view.onSeek = { [weak self] in self?.onSeek?($0) }
            panel.place(on: screen)
            panel.show(shown)
            kept[screen.id] = panel
        }
        for (id, panel) in panels where kept[id] !== panel { panel.orderOut(nil) }
        panels = kept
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
        // Not over apps that fill the screen, so that films and games are left alone.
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

    func place(on screen: NSScreen) {
        // Without a notch, it floats a little below the menu bar.
        let top = notch == nil ? screen.visibleFrame.maxY - 8 : screen.frame.maxY
        let middle = screen.notch?.midX ?? screen.frame.midX
        setFrame(
            NSRect(x: middle - view.frame.width / 2, y: top - view.frame.height, width: view.frame.width, height: view.frame.height),
            display: true
        )
    }

    func show(_ scene: LyricsScene?) {
        hiding?.cancel()
        if scene != nil { orderFrontRegardless() }
        view.show(scene)
        guard scene == nil, isVisible else { return }
        // It shrinks back into the notch first.
        hiding = Task {
            try? await Task.sleep(for: .seconds(0.6))
            if !Task.isCancelled { orderOut(nil) }
        }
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
