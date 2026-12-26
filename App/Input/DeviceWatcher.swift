import AppKit
import IOKit

/// Notices when trackpads and mice come and go, and when the Mac wakes up.
final class DeviceWatcher {
    private let onChange: () -> Void
    private var pending: Task<Void, Never>?
    private let port = IONotificationPortCreate(kIOMainPortDefault)

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(changed), name: name, object: nil)
        }

        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for kind in [kIOMatchedNotification, kIOTerminatedNotification] {
            var devices: io_iterator_t = 0
            IOServiceAddMatchingNotification(port, kind, IOServiceMatching("AppleMultitouchDevice"), { context, devices in
                DeviceWatcher.drain(devices)
                guard let context else { return }
                let watcher = Unmanaged<DeviceWatcher>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { watcher.changed() }
            }, context, &devices)
            // The notification only arms once the devices found so far have been looked at.
            Self.drain(devices)
        }
    }

    /// Devices need a moment before they can be opened, and they tend to change in bursts.
    @objc private func changed() {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if !Task.isCancelled { onChange() }
        }
    }

    private nonisolated static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}
