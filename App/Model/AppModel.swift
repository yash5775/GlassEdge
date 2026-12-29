import AppKit
import EdgeKit
import ServiceManagement

/// The app's state, and the place where all of its parts are connected.
final class AppModel: ObservableObject {
    enum Status {
        case needsAccess, paused, ready
    }

    @Published var settings: Settings {
        didSet {
            guard settings != oldValue else { return }
            settings.save()
            apply()
        }
    }

    @Published private(set) var access = Access.current
    /// Whether macOS's own dialog for that has been shown since GlassEdge was opened.
    @Published private(set) var hasAskedForAccess = false
    /// Whether someone is giving access in System Settings right now, with the panel as their guide.
    @Published private(set) var isGivingAccess = false
    @Published private(set) var opensAtLogin = false
    /// The setup guide stays until the first slide.
    @Published private(set) var isSetUp = UserDefaults.standard.bool(forKey: "isSetUp")

    /// Whether the panel is on screen. Finger positions and levels are only followed while it is.
    var isPanelOpen = false {
        didSet {
            apply()
            followLevels()
            if !isPanelOpen { isGivingAccess = false }
            if isPanelOpen { Task { opensAtLogin = await Self.isLoginItem() } }
        }
    }

    /// Called when access has just been given.
    var onAccess: (() -> Void)?

    let levels = Levels()
    let microphone = Microphone()
    let touchMap = TouchMap()
    let updater = Updater()

    private let nowPlaying = NowPlaying()
    private let edges: EdgeController
    private let lyrics = LiveLyrics()
    private let windows = WindowControl()
    private let swipes = SwipeGestures()
    private let linkedResizing = LinkedResizing()
    private let inputFilter: InputFilter
    private let shortcuts: WindowShortcuts
    private var devices: DeviceWatcher?
    private var levelUpdates: Task<Void, Never>?

    init() {
        settings = Settings.load()
        edges = EdgeController(
            levels: levels, nowPlaying: nowPlaying,
            corners: CornerActions(nowPlaying: nowPlaying, microphone: microphone)
        )
        inputFilter = InputFilter(swipes: swipes) { [linkedResizing, mover = windows.mover] in
            linkedResizing.mouseDown(at: $0)
            mover.mouseDown(at: $0)
        }
        shortcuts = WindowShortcuts { [windows] in windows.perform($0) }
    }

    var hasAccess: Bool { access == .full }

    var status: Status {
        if !hasAccess { .needsAccess } else if settings.isPaused { .paused } else { .ready }
    }

    func start() {
        AXElement.limitWaiting(to: 0.4)
        nowPlaying.onAvailabilityChange = { [weak self] in self?.apply() }
        nowPlaying.onSoundChange = { [lyrics] in lyrics.soundChanged() }
        nowPlaying.onLanding = { [lyrics] in lyrics.landing = $0 }
        lyrics.onJump = { [nowPlaying] in nowPlaying.jump(to: $0, in: $1) }
        lyrics.onRoom = { [room = windows.room] in room.keepFree($0) }
        nowPlaying.observe()
        devices = DeviceWatcher { TouchInput.shared.reattach() }
        edges.onEvent = { [weak self] in self?.didHandle($0) }
        windows.onTurn = { [weak self] in self?.tickForWindow() }

        Task { for await event in TouchInput.shared.events { edges.handle(event) } }
        Task { for await touches in TouchInput.shared.touches { touchMap.fingers.touches = touches } }
        Task { for await event in swipes.events { windows.handle(event) } }
        Task { for await _ in windows.mover.restores { tickForWindow() } }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [levels] _ in MainActor.assumeIsolated { levels.monitors.reset() } }

        watchAccess()
        apply()
    }

    /// Puts everything back that would stay changed after GlassEdge has quit.
    func stop() {
        windows.room.giveUp()
    }

    /// Passes the settings on to everything that depends on them.
    private func apply() {
        let isActive = status == .ready
        edges.settings = settings
        updater.isEnabled = settings.checksForUpdates
        var words = settings.lyrics
        words.isEnabled = words.isEnabled && isActive
        lyrics.apply(words)

        var input = TouchInput.Options()
        input.edges = settings.edgeConfig
        input.isActive = isActive
        input.sharesTouches = isPanelOpen
        input.usesMouse = settings.usesMagicMouse
        input.hasMedia = nowPlaying.hasMedia
        input.typingPause = settings.typingPause
        TouchInput.shared.apply(input)

        swipes.apply(.init(
            windows: isActive && settings.windowSwipes, dock: isActive && settings.dockSwipes,
            typingPause: settings.typingPause
        ))
        linkedResizing.setEnabled(isActive && settings.linkedResizing)
        shortcuts.isEnabled = isActive && settings.windowShortcuts
        edges.pointer.setEnabled(isActive && settings.holdsPointer)
        // Looking at every click and scroll isn't free, so only do it when something needs it.
        let needsFilter = !settings.corners.isEmpty || settings.edgeConfig.usesMediaButtons || settings.windowSwipes
            || settings.dockSwipes || settings.linkedResizing || settings.windowShortcuts
            || settings.usesMagicMouse || settings.slidesWithTwoFingers
        inputFilter.setEnabled(isActive && needsFilter)
    }

    private func didHandle(_ event: EdgeEvent) {
        touchMap.show(event)
        if case .slideEnded = event, !isSetUp {
            isSetUp = true
            UserDefaults.standard.set(true, forKey: "isSetUp")
        }
    }

    private func followLevels() {
        levelUpdates?.cancel()
        guard isPanelOpen else { return }
        microphone.refresh()
        levelUpdates = Task {
            repeat { levels.refresh() } while (try? await Task.sleep(nanoseconds: 100_000_000)) != nil
        }
    }

    /// Moves on to the next strength and lets the trackpad show how that feels.
    func changeHaptics() {
        let strengths = Haptics.Strength.allCases
        let next = strengths.firstIndex(of: settings.haptics)! + 1
        settings.haptics = strengths[next % strengths.count]
        edges.tick()
    }

    /// Switches the ticks for windows, and lets the trackpad show how they feel.
    func setWindowHaptics(_ isOn: Bool) {
        settings.windowHaptics = isOn
        tickForWindow()
    }

    private func tickForWindow() {
        if settings.windowHaptics { edges.tick() }
    }

    // MARK: - Access

    /// Shows macOS's own dialog the first time, which also puts GlassEdge on the list in System Settings.
    /// After that, opens the list directly. Since macOS 27.3 there may be no dialog, so the list opens at once.
    func requestAccess() {
        let isFirstTime = !hasAskedForAccess
        if isFirstTime {
            Access.request()
            hasAskedForAccess = true
        }
        isGivingAccess = Access.isAddedByHand
        if !isFirstTime || Access.isAddedByHand { NSWorkspace.shared.open(Access.list) }
    }

    /// Nothing official announces that this permission changed, so look now and then.
    private func watchAccess() {
        Task {
            while true {
                try? await Task.sleep(nanoseconds: hasAccess ? 5_000_000_000 : 1_000_000_000)
                checkAccess()
            }
        }
    }

    private func checkAccess() {
        let current = Access.current
        guard current != access else { return }
        access = current
        apply()
        if hasAccess {
            isGivingAccess = false
            onAccess?()
        }
    }

    // MARK: - Open at login

    func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            opensAtLogin = isOn
        } catch {
            // Most often because it was switched off in System Settings, where it has to be allowed again.
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    /// Takes a moment, because another process has to answer.
    @concurrent private nonisolated static func isLoginItem() async -> Bool {
        SMAppService.mainApp.status == .enabled
    }
}
