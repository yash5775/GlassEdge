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

    /// - Returns: Whether there was such a button.
    @concurrent static func press(_ command: MediaCommand, of player: MediaPlayer) async -> Bool {
        guard let button = await find(classes(of: command), among: \.buttons, of: player) else { return false }
        // Safari can answer too late although it did it, so a second try could undo the first one.
        let hasAnswer = button.perform(kAXPressAction)
        log.notice("Pressed, answered: \(hasAnswer)")
        return true
    }

    /// Looks for a part of the page that can be seen in Safari, or in a web app made with it.
    ///
    /// - Parameters:
    ///   - classes: What it's called in the code of the page. One of them is enough.
    ///   - parts: Gives the parts of the page that it's one of.
    static func find(
        _ classes: Set<String>, among parts: (AXElement) -> [AXElement], of player: MediaPlayer
    ) async -> AXElement? {
        let bundle = player.app ?? "com.apple.Safari"
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first else { return nil }
        // Nobody has heard anything of a video that `inPage` stands for. On YouTube it's still what the page is
        // for, but elsewhere it could be an ad.
        let isGuess = player.process == app.processIdentifier
        var count = 0
        // Safari starts to describe a page when it's asked for the first time, and has no answer until then.
        for attempt in 1...4 {
            count = 0
            var isDescribed = true
            for window in AXElement.application(app.processIdentifier).windows {
                for page in window.pages {
                    count += 1
                    if isGuess, let host = page.url?.host(), !host.hasSuffix("youtube.com") { continue }
                    let parts = parts(page)
                    if let part = parts.first(where: { !classes.isDisjoint(with: $0.classes) }) {
                        log.notice("Found after \(attempt) looks")
                        return part
                    }
                    if parts.isEmpty { isDescribed = false }
                }
            }
            if count > 0, isDescribed { break }
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
        log.notice("Not found on \(count) pages")
        return nil
    }

    /// Stands for a video on the page someone looks at, whether macOS knows about it or not. `nil` for apps that
    /// aren't Safari.
    static func inPage(of app: NSRunningApplication) -> MediaPlayer? {
        guard let bundle = app.bundleIdentifier, isSafari(bundle) else { return nil }
        return MediaPlayer(process: app.processIdentifier, bundle: "com.apple.WebKit.GPU", app: bundle)
    }

    /// Whether it's Safari, or a web app made with it.
    static func isSafari(_ bundle: String) -> Bool {
        bundle == "com.apple.Safari" || bundle == "com.apple.SafariTechnologyPreview"
            || bundle.hasPrefix("com.apple.Safari.WebApp")
    }
}
