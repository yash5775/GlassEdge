import CoreGraphics
import EdgeKit
import Foundation

/// Does what the edges ask for: presses keys, moves through tracks and runs corner actions.
final class EdgeController {
    var settings = Settings()
    /// Called for every event, after it has been carried out.
    var onEvent: ((EdgeEvent) -> Void)?

    let pointer = PointerHold()
    private let haptics = Haptics()
    private let levels: Levels
    private let nowPlaying: NowPlaying
    private let corners: CornerActions

    private struct Slide {
        let control: EdgeControl
        /// Where the level should be by now. Readings lag behind when keys are pressed quickly.
        var level: Double?
        var isMuted: Bool
        var lastLimitPress = -TimeInterval.infinity
        /// The external monitor whose brightness changes, if it's one macOS can't control.
        var monitor: CGDirectDisplayID?
    }

    private var slide: Slide?
    private var watchdog: Task<Void, Never>?
    /// Not every Mac reacts to the keys for the keyboard light. `nil` until that has been tried.
    private var hasKeyLightKeys: Bool?

    init(levels: Levels, nowPlaying: NowPlaying, corners: CornerActions) {
        self.levels = levels
        self.nowPlaying = nowPlaying
        self.corners = corners
        nowPlaying.onHiddenControls = { [pointer] in pointer.stir(over: $0) }
    }

    func handle(_ event: EdgeEvent) {
        switch event {
        case .edgeTouched: pointer.remember()
        case .slideBegan(let control): begin(control)
        case .step(_, let direction, let isFine): step(direction, isFine: isFine)
        case .scrubbed(let offset): nowPlaying.moveSeek(to: offset)
        case .skip(let command), .mediaTap(let command): run(command)
        case .slideEnded: end()
        case .cornerTap(let corner, let count): tap(corner, count: count)
        }
        onEvent?(event)
    }

    // MARK: - Slides

    private func begin(_ control: EdgeControl) {
        if settings.holdsPointer { pointer.begin() }
        levels.refresh()

        var slide = Slide(control: control, level: levels[control], isMuted: levels.isMuted)
        if control == .brightness, settings.monitorBrightness, let display = Display.underPointer?.id,
           CGDisplayIsBuiltin(display) == 0, !DisplayBrightness.isAdjustable(display) {
            slide.monitor = display
            slide.level = levels.monitors.level(of: display)
        }
        self.slide = slide

        if control == .media, settings.mediaSlide == .seek {
            nowPlaying.sensitivity = settings.sensitivity
            nowPlaying.beginSeeking { [weak self] in self?.tick() }
        }
        watchForSilence()
    }

    private func end() {
        guard let slide else { return }
        self.slide = nil
        watchdog?.cancel()
        pointer.end()
        if slide.control == .media { nowPlaying.endSeeking() }
        refreshLevelsSoon()
    }

    private func step(_ direction: StepDirection, isFine: Bool) {
        guard var slide else { return }
        defer { self.slide = slide }

        let change = (direction == .up ? 1.0 : -1.0) / (isFine ? 64 : 16)
        if let level = slide.level {
            let isAtLimit = direction == .up ? level > 0.999 : level < 0.001
            // Turning up a muted Mac always does something, because it unmutes.
            if isAtLimit, !(slide.isMuted && direction == .up) {
                // Nothing is left to change. Pressing the key now and then keeps macOS's indicator in view.
                let now = ProcessInfo.processInfo.systemUptime
                guard slide.monitor == nil, now - slide.lastLimitPress > 0.5 else { return }
                slide.lastLimitPress = now
                press(slide.control, direction, isFine: isFine)
                return
            }
            slide.level = min(max(level + change, 0), 1)
        }
        if direction == .up { slide.isMuted = false }

        tick()
        if let monitor = slide.monitor {
            levels.monitors.change(monitor, by: change) { [weak self] in
                self?.press(.brightness, direction, isFine: isFine)
            }
        } else if slide.control == .keyLight, hasKeyLightKeys != true {
            tryKeyLightKeys(direction, isFine: isFine, wanted: slide.level)
        } else {
            press(slide.control, direction, isFine: isFine)
        }
        refreshLevelsSoon()
    }

    /// The only thing GlassEdge does to volume and brightness. macOS changes the level and shows its own
    /// indicator, exactly as if the key on the keyboard had been pressed.
    private func press(_ control: EdgeControl, _ direction: StepDirection, isFine: Bool) {
        let key: MediaKey? = switch (control, direction) {
        case (.volume, .up): .volumeUp
        case (.volume, .down): .volumeDown
        case (.brightness, .up): .brightnessUp
        case (.brightness, .down): .brightnessDown
        case (.keyLight, .up): .keyLightUp
        case (.keyLight, .down): .keyLightDown
        case (.media, _): nil
        }
        key?.press(isFine: isFine)
    }

    /// Presses the key and looks whether anything happened. If not, the light is set directly from then on.
    private func tryKeyLightKeys(_ direction: StepDirection, isFine: Bool, wanted: Double?) {
        guard let light = levels.keyboardLight else { return }
        if hasKeyLightKeys == false {
            if let wanted { light.level = wanted }
            return
        }
        let before = light.level
        press(.keyLight, direction, isFine: isFine)
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard hasKeyLightKeys == nil, !light.isSuppressed else { return }
            hasKeyLightKeys = abs(light.level - before) > 0.001
            if hasKeyLightKeys == false, let wanted = slide?.level ?? wanted { light.level = wanted }
        }
    }

    /// Without this, a trackpad that is switched off mid-slide would leave the pointer hidden.
    private func watchForSilence() {
        watchdog?.cancel()
        watchdog = Task {
            while (try? await Task.sleep(nanoseconds: 500_000_000)) != nil {
                TouchInput.shared.cancelIfStale()
            }
        }
    }

    // MARK: - Taps and swipes

    private func run(_ command: MediaCommand) {
        guard nowPlaying.hasMedia else {
            nowPlaying.send(command)  // looks again first
            return
        }
        tick()
        nowPlaying.send(command)
    }

    private func tap(_ corner: Corner, count: Int) {
        guard count == 2, let action = settings.corners[corner] else { return }
        tick()
        corners.perform(action)
        refreshLevelsSoon()
    }

    // MARK: - Feedback

    func tick() {
        haptics.tick(settings.haptics, on: TouchInput.shared.currentDevice)
    }

    private func refreshLevelsSoon() {
        Task {
            try? await Task.sleep(nanoseconds: 60_000_000)
            levels.refresh()
        }
    }
}
