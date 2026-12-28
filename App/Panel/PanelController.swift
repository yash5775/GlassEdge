import AppKit
import SwiftUI

/// The panel below the menu bar icon.
final class PanelController: NSObject, NSWindowDelegate {
    static let cornerRadius: CGFloat = if #available(macOS 26.0, *) { 26 } else { 14 }

    /// Called when the panel opens or closes.
    var onChange: ((_ isOpen: Bool) -> Void)?

    private let model: AppModel
    private let panel = Panel()
    private let motion: PanelMotion
    private let navigation = PanelNavigation()
    private let content: NSHostingController<PanelView>
    private var clickMonitor: Any?
    private var top: CGFloat = 0

    init(model: AppModel) {
        self.model = model
        content = NSHostingController(rootView: PanelView(model: model, navigation: navigation))
        motion = PanelMotion(panel: panel)
        super.init()
        navigation.onHeightChange = { [weak self] in self?.fit(to: $0) }
        // The window decides about its size itself, so that its top edge stays in place.
        content.sizingOptions = []
        panel.contentView = Backdrop.make(cornerRadius: Self.cornerRadius, content: content.view)
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.close() }
        // The first layout takes a while. Done now, the first click opens the panel as fast as any other.
        DispatchQueue.main.async { [content] in content.view.layoutSubtreeIfNeeded() }
    }

    /// The panel is still on screen for a moment after it was closed.
    private(set) var isOpen = false

    /// `nil` follows the Mac's own appearance.
    var appearance: NSAppearance? {
        get { panel.appearance }
        set { panel.appearance = newValue }
    }

    func open(below icon: NSRect, on screen: NSScreen, showsSettings: Bool = false) {
        guard !isOpen else { return }
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        top = min(icon.minY, screen.visibleFrame.maxY) - 5

        // Whatever was open last time goes away before the panel shows, not in front of everyone.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            navigation.maxHeight = top - area.minY
            navigation.showsSettings = showsSettings
            navigation.editsCorners = false
        }
        content.view.layoutSubtreeIfNeeded()

        let x = min(max(icon.midX - PanelView.width / 2, area.minX), area.maxX - PanelView.width)
        let height = content.sizeThatFits(in: NSSize(width: PanelView.width, height: 0)).height
        panel.setFrame(NSRect(x: x, y: top - height, width: PanelView.width, height: height), display: true)
        isOpen = true
        panel.ignoresMouseEvents = false
        motion.open(from: NSPoint(x: icon.midX, y: icon.midY))

        // The panel notices by itself when another window becomes active. Clicks on the menu bar and the
        // Dock don't do that.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            if !icon.contains(NSEvent.mouseLocation) { self?.closeUnlessGuiding() }
        }
        onChange?(true)
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        clickMonitor.map(NSEvent.removeMonitor)
        clickMonitor = nil
        panel.ignoresMouseEvents = true
        motion.close()
        onChange?(false)
    }

    func windowDidResignKey(_ notification: Notification) {
        closeUnlessGuiding()
    }

    /// The steps for giving access stay on screen while they're followed in System Settings.
    private func closeUnlessGuiding() {
        if !model.isGivingAccess { close() }
    }

    /// Follows the height of the content. The top edge stays where it is.
    private func fit(to height: CGFloat) {
        guard isOpen, height != panel.frame.height else { return }
        let frame = NSRect(x: panel.frame.minX, y: top - height, width: PanelView.width, height: height)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.2
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            panel.animator().setFrame(frame, display: true)
        }
    }
}

/// Takes keyboard input without making GlassEdge the active app.
private final class Panel: NSPanel {
    var onCancel: (() -> Void)?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: PanelView.width, height: 1),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        title = "GlassEdge"
        level = .statusBar
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        // PanelMotion animates it instead.
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}
