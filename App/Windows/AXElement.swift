import ApplicationServices

/// Something of another app that Accessibility can describe and change: a window, a button, a Dock item.
nonisolated struct AXElement: @unchecked Sendable {
    private let raw: AXUIElement

    static func application(_ pid: pid_t) -> AXElement {
        AXElement(raw: AXUIElementCreateApplication(pid))
    }

    /// The front-most element at a point, whichever app it belongs to. The origin is at the top left.
    static func at(_ point: CGPoint) -> AXElement? {
        AXElement(raw: AXUIElementCreateSystemWide()).element(at: point)
    }

    /// An app that hangs must not take GlassEdge down with it.
    static func limitWaiting(to seconds: Float) {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), seconds)
    }

    func element(at point: CGPoint) -> AXElement? {
        var found: AXUIElement?
        AXUIElementCopyElementAtPosition(raw, Float(point.x), Float(point.y), &found)
        return found.map(AXElement.init)
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(raw, &pid) == .success ? pid : nil
    }

    var role: String? { value(kAXRoleAttribute) as? String }
    var subrole: String? { value(kAXSubroleAttribute) as? String }
    var parent: AXElement? { element(kAXParentAttribute) }
    var url: URL? { value(kAXURLAttribute) as? URL }

    func perform(_ action: String) -> Bool {
        AXUIElementPerformAction(raw, action as CFString) == .success
    }

    // MARK: - Windows

    /// Elements of an app that stand for its windows, front to back.
    var windows: [AXElement] {
        (value(kAXWindowsAttribute) as? [AXUIElement] ?? []).map(AXElement.init)
    }

    var focusedWindow: AXElement? { element(kAXFocusedWindowAttribute) }

    /// The number the window server knows this window by.
    var windowID: CGWindowID? {
        var id: CGWindowID = 0
        return Self.getWindowID?(raw, &id) == .success ? id : nil
    }

    var isFullScreen: Bool {
        get { value("AXFullScreen") as? Bool ?? false }
        nonmutating set { set("AXFullScreen", to: newValue as CFBoolean) }
    }

    var isMinimized: Bool {
        get { value(kAXMinimizedAttribute) as? Bool ?? false }
        nonmutating set { set(kAXMinimizedAttribute, to: newValue as CFBoolean) }
    }

    /// Position and size, with the origin at the top left of the main display.
    var frame: CGRect? {
        var frame = CGRect.zero
        guard let position = value(kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = value(kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID(),
              AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        else { return nil }
        return frame
    }

    /// Moves and resizes a window in one go, also to another display.
    func setFrame(_ frame: CGRect) {
        withoutSlowSteps {
            // macOS keeps windows on their display while they move, so the size has to be set on both ends.
            setSize(frame.size)
            setPosition(frame.origin)
            setSize(frame.size)
        }
    }

    /// Changes the size of a window that is being dragged.
    /// - Parameters:
    ///   - fit: Where the window has room for its new size. macOS cuts off what would stick out of the
    ///     display.
    ///   - origin: Where the window goes after that. Asked for last, because the drag goes on meanwhile.
    func setSize(_ size: CGSize, at fit: CGPoint, thenMoveTo origin: () -> CGPoint) {
        withoutSlowSteps {
            setPosition(fit)
            setSize(size)
            setPosition(origin())
        }
    }

    private func withoutSlowSteps(_ change: () -> Void) {
        // Assistive tools can switch this on for an app, and its windows then move in slow steps.
        let app = pid.map(Self.application)
        let isEnhanced = app?.value("AXEnhancedUserInterface") as? Bool ?? false
        if isEnhanced { app?.set("AXEnhancedUserInterface", to: kCFBooleanFalse) }
        defer { if isEnhanced { app?.set("AXEnhancedUserInterface", to: kCFBooleanTrue) } }

        change()
    }

    /// Follows a neighbor that is being resized. Takes one step less than `setFrame`, in the order that
    /// keeps the outer edge still.
    func follow(_ frame: CGRect, from old: CGRect) {
        if frame.width < old.width || frame.height < old.height {
            setSize(frame.size)
            setPosition(frame.origin)
        } else {
            setPosition(frame.origin)
            setSize(frame.size)
        }
    }

    func setPosition(_ position: CGPoint) {
        var position = position
        if let value = AXValueCreate(.cgPoint, &position) { set(kAXPositionAttribute, to: value) }
    }

    private func setSize(_ size: CGSize) {
        var size = size
        if let value = AXValueCreate(.cgSize, &size) { set(kAXSizeAttribute, to: value) }
    }

    /// Brings a window in front of everything else.
    func raise() {
        _ = perform(kAXRaiseAction)
        if let pid { Self.application(pid).bringToFront() }
    }

    /// Makes an app the active one.
    func bringToFront() {
        set(kAXFrontmostAttribute, to: kCFBooleanTrue)
    }

    // MARK: - Websites

    /// The websites that can be seen in a window.
    var pages: [AXElement] {
        var pages: [AXElement] = []
        var waiting = [self]
        while let element = waiting.popLast() {
            switch element.role {
            case "AXWebArea": pages.append(element)
            case kAXWindowRole, kAXGroupRole, kAXSplitGroupRole, kAXTabGroupRole, kAXScrollAreaRole:
                waiting += element.children.reversed()
            default: break
            }
        }
        return pages
    }

    var buttons: [AXElement] { search("AXButtonSearchKey") }

    /// Everything on a website that the Tab key goes to, like the time bar of a video.
    var stops: [AXElement] { search("AXKeyboardFocusableSearchKey") }

    /// Asking a website for its parts like this is much faster than going through all of them.
    private func search(_ key: String) -> [AXElement] {
        // A long page needs a moment when it's asked for the first time.
        AXUIElementSetMessagingTimeout(raw, 1.5)
        let search: [String: Any] = [
            "AXSearchKey": key, "AXDirection": "AXDirectionNext", "AXResultsLimit": 200,
            "AXImmediateDescendantsOnly": false, "AXVisibleOnly": false,
        ]
        var found: CFTypeRef?
        AXUIElementCopyParameterizedAttributeValue(
            raw, "AXUIElementsForSearchPredicate" as CFString, search as CFDictionary, &found
        )
        return (found as? [AXUIElement] ?? []).map(AXElement.init)
    }

    /// The names a website's own code uses for one of its parts.
    var classes: [String] { value("AXDOMClassList") as? [String] ?? [] }

    // MARK: - Menus

    enum Shortcut {
        case space, commandLeft, commandRight
    }

    /// Everything in the menus of an app. Submenus aren't included.
    var menuItems: [AXElement] {
        let menus = element(kAXMenuBarAttribute)?.children.flatMap(\.children) ?? []
        return menus.flatMap(\.children)
    }

    /// Only the ones that players use.
    var shortcut: Shortcut? {
        // Without any other bit, 0 stands for ⌘ alone. 8 stands for no ⌘.
        guard let modifiers = value(kAXMenuItemCmdModifiersAttribute) as? Int, modifiers == 0 || modifiers == 8 else { return nil }
        let key = value(kAXMenuItemCmdVirtualKeyAttribute) as? Int
        let glyph = value(kAXMenuItemCmdGlyphAttribute) as? Int
        if modifiers == 8 {
            let isSpace = key == 49 || glyph == 9 || value(kAXMenuItemCmdCharAttribute) as? String == " "
            return isSpace ? .space : nil
        }
        if key == 123 || glyph == 100 { return .commandLeft }
        return key == 124 || glyph == 101 ? .commandRight : nil
    }

    // MARK: - Sliders

    /// The sliders in a window. Lists and websites can be endless, and no player has its time bar in one.
    var sliders: [AXElement] {
        var sliders: [AXElement] = []
        var waiting = [self]
        var next = 0
        while next < min(waiting.count, 400) {
            let element = waiting[next]
            next += 1
            switch element.role {
            case kAXSliderRole: sliders.append(element)
            case kAXTableRole, kAXOutlineRole, kAXListRole, kAXBrowserRole, "AXWebArea": break
            default: waiting += element.children
            }
        }
        return sliders
    }

    var range: ClosedRange<Double>? {
        guard let least = value(kAXMinValueAttribute) as? Double, let most = value(kAXMaxValueAttribute) as? Double,
              least < most
        else { return nil }
        return least...most
    }

    var number: Double? { value(kAXValueAttribute) as? Double }

    /// Whether its value can be changed.
    var isAdjustable: Bool {
        var isSettable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(raw, kAXValueAttribute as CFString, &isSettable) == .success && isSettable.boolValue
    }

    func set(number: Double) -> Bool { set(kAXValueAttribute, to: number as CFNumber) }
    func increment() -> Bool { perform(kAXIncrementAction) }
    func decrement() -> Bool { perform(kAXDecrementAction) }

    // MARK: - Attributes

    private var children: [AXElement] {
        (value(kAXChildrenAttribute) as? [AXUIElement] ?? []).map(AXElement.init)
    }

    private func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(raw, attribute as CFString, &value)
        return value
    }

    private func element(_ attribute: String) -> AXElement? {
        guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return AXElement(raw: value as! AXUIElement)
    }

    @discardableResult private func set(_ attribute: String, to value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(raw, attribute as CFString, value) == .success
    }

    private static let getWindowID = PrivateFramework.hiServices.function(
        "_AXUIElementGetWindow", as: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self)
}
