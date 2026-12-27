import AppKit
import Combine
import SwiftUI

/// GlassEdge's place in the menu bar. A click opens the panel, a secondary click a short menu.
final class MenuBarIcon: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let model: AppModel
    private let panel: PanelController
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
            // The button switches its highlight off when the mouse button comes up.
            DispatchQueue.main.async { self?.item.button?.highlight(self?.panel.isOpen ?? false) }
        }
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
        let isMuted = model.microphone.isMuted
        item.button?.image = isMuted
            ? NSImage(systemSymbolName: "mic.slash.fill", accessibilityDescription: "GlassEdge, microphone muted")
            : Self.icon
        item.button?.appearsDisabled = !isMuted && model.status != .ready
        panel.appearance = switch model.settings.appearance {
        case .automatic: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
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

    // MARK: - Image

    /// A trackpad with its right edge filled in.
    private static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let pad = CGRect(x: 1.75, y: 3.75, width: 14.5, height: 10.5)
            context.addPath(RoundedRectangle(cornerRadius: 3, style: .continuous).path(in: pad).cgPath)
            context.setLineWidth(1.5)
            context.strokePath()
            let edge = CGRect(x: 11.5, y: 5.75, width: 2.75, height: 6.5)
            context.addPath(RoundedRectangle(cornerRadius: 1.2, style: .continuous).path(in: edge).cgPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "GlassEdge"
        return image
    }()
}

extension NSApplication {
    @objc func showAbout() {
        activate(ignoringOtherApps: true)
        orderFrontStandardAboutPanel(nil)
    }
}
