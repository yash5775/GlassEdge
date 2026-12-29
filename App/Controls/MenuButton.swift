import ApplicationServices
import EdgeKit
import os

/// The menu item of an app that plays and pauses, chosen the way VoiceOver does it.
///
/// While an iPhone is connected over AirPlay, macOS passes media commands to no other player. Apps that play
/// something have a menu for it though, and it works while they're in the background.
nonisolated enum MenuButton {
    private static let log = Logger(subsystem: "app.glassedge.mac", category: "MenuButton")

    /// Almost all of them use the same keys, and those are the same in every language.
    private static func shortcut(for command: MediaCommand) -> AXElement.Shortcut {
        switch command {
        case .playPause: .space
        case .next: .commandRight
        case .previous: .commandLeft
        }
    }

    /// - Returns: Whether the app has such a menu item.
    @concurrent static func press(_ command: MediaCommand, of player: MediaPlayer) async -> Bool {
        let shortcut = shortcut(for: command)
        guard let item = AXElement.application(player.process).menuItems.first(where: { $0.shortcut == shortcut }) else {
            log.notice("No menu item in \(player.bundle, privacy: .public)")
            return false
        }
        // The answer can come too late although it was done, so nothing else is tried after this.
        let hasAnswer = item.perform(kAXPressAction)
        log.notice("Chose the menu item in \(player.bundle, privacy: .public), answered: \(hasAnswer)")
        return true
    }
}
