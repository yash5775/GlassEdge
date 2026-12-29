import AppKit
import EdgeKit
import os

/// The buttons of a video player on a website in Safari, pressed the way VoiceOver does it.
///
/// macOS passes media commands only to the player it calls active. A video can't become that one while an
/// iPhone is connected over AirPlay, so this is the only way to reach it then.
nonisolated enum PageButton {
    private static let log = Logger(subsystem: "app.glassedge.mac", category: "PageButton")

    /// How the buttons are called in the code of YouTube and of Safari's own player. Unlike the names people
    /// see, these are the same in every language.
    private static func classes(of command: MediaCommand) -> Set<String> {
        switch command {
        case .playPause: ["ytp-play-button", "play-pause"]
        case .next: ["ytp-next-button"]
        case .previous: ["ytp-prev-button"]
        }
    }

    /// Presses a button on the page that can be seen in Safari, or in a web app made with it.
    ///
    /// - Returns: Whether there was such a button.
    @concurrent static func press(_ command: MediaCommand, of player: MediaPlayer) async -> Bool {
        let bundle = player.app ?? "com.apple.Safari"
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first else { return false }
        let classes = classes(of: command)
        var pages = 0
        // Safari starts to describe a page when it's asked for the first time, and has no answer until then.
        for attempt in 1...4 {
            pages = 0
            for page in AXElement.application(app.processIdentifier).windows.lazy.flatMap(\.pages) {
                pages += 1
                guard let button = page.buttons.first(where: { !classes.isDisjoint(with: $0.classes) }) else { continue }
                // Safari can answer too late although it did it, so a second try could undo the first one.
                let hasAnswer = button.perform(kAXPressAction)
                log.notice("Pressed after \(attempt) looks, answered: \(hasAnswer)")
                return true
            }
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
        log.notice("No button on \(pages) pages")
        return false
    }
}
