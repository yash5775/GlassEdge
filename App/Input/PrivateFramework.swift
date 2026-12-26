import Foundation

/// A framework that isn't part of the public SDK, opened while the app runs.
///
/// Every function looked up here is optional. If a macOS update drops one, the feature that needs it
/// switches itself off and the rest of the app keeps working.
nonisolated struct PrivateFramework: @unchecked Sendable {
    static let hiServices = PrivateFramework(
        path: "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices"
    )

    private let handle: UnsafeMutableRawPointer?

    init(_ name: String) {
        self.init(path: "/System/Library/PrivateFrameworks/\(name).framework/\(name)")
    }

    init(path: String) {
        handle = dlopen(path, RTLD_LAZY)
    }

    /// `T` has to be a `@convention(c)` function type that matches the function exactly.
    func function<T>(_ name: String, as type: T.Type = T.self) -> T? {
        guard let handle, let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }
}
