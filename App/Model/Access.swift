import ApplicationServices

/// What macOS lets GlassEdge do in other apps: press keys, see clicks, move windows. The permission was called
/// Accessibility for a long time. Since macOS 27.3 it is System & App Protection Override.
enum Access {
    case none
    /// Only for apps picked one by one, which is possible since macOS 27.3. The keys and the Dock need more.
    case someApps
    case full

    static var current: Access {
        guard AXIsProcessTrusted() else { return .none }
        if #available(macOS 27.3, *) {
            let everything = [kAXTrustedCheckOptionTargetBundleIdentifier: kAXTrustedCheckTargetAllApplications]
            return AXIsProcessTrustedWithOptions(everything as CFDictionary) ? .full : .someApps
        }
        return .full
    }

    /// Whether GlassEdge has to be added to the list with the plus button, instead of only being switched on.
    static let isAddedByHand: Bool = if #available(macOS 27.3, *) { true } else { false }

    /// The list in System Settings. The link kept its name when the permission got a new one.
    static let list = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    /// Lets macOS ask.
    static func request() {
        var options: [String: Any] = ["AXTrustedCheckOptionPrompt": true]
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier as String] = kAXTrustedCheckTargetAllApplications
        }
        AXIsProcessTrustedWithOptions(options as CFDictionary)
    }
}
