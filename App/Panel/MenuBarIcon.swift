import AppKit
import Combine

/// GlassEdge's place in the menu bar. A click opens the panel, a secondary click a short menu.
final class MenuBarIcon: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let model: AppModel
    private let panel: PanelController
    private let glyph = MenuBarGlyph()
    private var changes: Set<AnyCancellable> = []

    init(model: AppModel) {
        self.model = model
        panel = PanelController(model: model)
        super.init()

        item.button?.target = self
        item.button?.action = #selector(click)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])

        panel.onChange = { [weak self] isOpen in
            self?.model.isPanelOpen = isOpen
            self?.glyph.show(isOpen: isOpen)
            // The button switches its highlight off when the mouse button comes up.
            DispatchQueue.main.async { self?.item.button?.highlight(self?.panel.isOpen ?? false) }
        }
        glyph.onChange = { [weak self] in self?.showImage() }
        model.objectWillChange.merge(with: model.microphone.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.update() }
            .store(in: &changes)
        update()
    }

    func openPanel(showsSettings: Bool = false) {
        guard let icon = item.button?.window, let screen = icon.screen ?? .main else { return }
        panel.open(below: icon.frame, on: screen, showsSettings: showsSettings)
    }

    private func update() {
        showImage()
        item.button?.appearsDisabled = !model.microphone.isMuted && model.status != .ready
        panel.appearance = switch model.settings.appearance {
        case .automatic: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    private func showImage() {
        item.button?.image = model.microphone.isMuted
            ? NSImage(systemSymbolName: "mic.slash.fill", accessibilityDescription: "GlassEdge, microphone muted")
            : glyph.image
    }

    // MARK: - Clicks

    @objc private func click() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true {
            panel.close()
            showMenu()
        } else if panel.isOpen {
            panel.close()
        } else {
            openPanel()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: model.settings.isPaused ? "Resume GlassEdge" : "Pause GlassEdge",
                     action: #selector(togglePause), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "About GlassEdge", action: #selector(NSApplication.showAbout), keyEquivalent: "")
        menu.addItem(withTitle: "Quit GlassEdge", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        // With a menu of its own the item would open it on every click, so it only has one for now.
        item.menu = menu
        item.button?.performClick(nil)
    }

    func menuDidClose(_ menu: NSMenu) {
        item.menu = nil
    }

    @objc private func togglePause() {
        model.settings.isPaused.toggle()
    }

    @objc private func openSettings() {
        openPanel(showsSettings: true)
    }
}

extension NSApplication {
    @objc func showAbout() {
        activate(ignoringOtherApps: true)
        orderFrontStandardAboutPanel(nil)
    }
}
