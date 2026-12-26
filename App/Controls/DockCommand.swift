import Foundation

/// Things the Dock does for the whole screen.
enum DockCommand: String {
    case missionControl = "com.apple.expose.awake"
    case appWindows = "com.apple.expose.front.awake"
    case showDesktop = "com.apple.showdesktop.awake"

    func send() {
        Self.sendNotification?(rawValue as CFString, 0)
    }

    private static let sendNotification = PrivateFramework.hiServices.function(
        "CoreDockSendNotification", as: (@convention(c) (CFString, Int) -> Void).self)
}
