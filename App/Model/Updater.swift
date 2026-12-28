import AppKit
import Combine
import Security

/// Looks for a newer GlassEdge on GitHub and puts it in the place of this one.
final class Updater: ObservableObject {
    enum State: Equatable {
        case none, available(version: String), installing, failed
    }

    @Published private(set) var state = State.none

    /// Whether to look for a new version now and once a day.
    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            checks?.cancel()
            checks = isEnabled ? Task { await keepChecking() } : nil
            if !isEnabled, state != .installing { state = .none }
        }
    }

    private var checks: Task<Void, Never>?
    private var download: URL?

    private nonisolated static let latest = URL(string: "https://api.github.com/repos/yash5775/GlassEdge/releases/latest")!
    private nonisolated static let website = URL(string: "https://glassedge.plyxs.in/#install")!
    /// Keeps no cookies and nothing on the disk.
    private nonisolated static let session = URLSession(configuration: .ephemeral)

    // MARK: - Looking

    private func keepChecking() async {
        while !Task.isCancelled {
            // Without an answer, most often because the Mac is offline, try again sooner.
            let hasAnswer = await check()
            try? await Task.sleep(for: .seconds(hasAnswer ? 86_400 : 3_600))
        }
    }

    /// - Returns: Whether GitHub answered.
    private func check() async -> Bool {
        guard let release = try? await Release.read(from: Self.latest, with: Self.session) else { return false }
        guard isEnabled, state != .installing else { return true }
        if release.version.isNewer(than: Bundle.main.version), let file = release.file {
            download = file
            state = .available(version: release.version)
        } else {
            state = .none
        }
        return true
    }

    // MARK: - Installing

    /// Replaces this app and opens the new one.
    func install() {
        guard let download, case .available = state else { return }
        state = .installing
        Task {
            do {
                try await Self.install(from: download, over: Bundle.main.bundleURL, replacing: Bundle.main.version)
                try Self.openAfterQuitting(Bundle.main.bundleURL)
                NSApp.terminate(nil)
            } catch {
                state = .failed
            }
        }
    }

    /// For when the app can't replace itself, for example because another user put it in Applications.
    func openWebsite() {
        NSWorkspace.shared.open(Self.website)
    }

    @concurrent nonisolated static func install(from file: URL, over app: URL, replacing version: String) async throws {
        let files = FileManager.default
        // On the same disk as the app, so that the two can change places in one step.
        let folder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? files.removeItem(at: folder) }

        let (download, _) = try await session.download(from: file)
        let image = folder.appendingPathComponent("GlassEdge.dmg")
        try files.moveItem(at: download, to: image)

        let disk = folder.appendingPathComponent("disk"), new = folder.appendingPathComponent("GlassEdge.app")
        try run("/usr/bin/hdiutil", "attach", image.path, "-mountpoint", disk.path, "-nobrowse", "-readonly", "-quiet")
        defer { try? run("/usr/bin/hdiutil", "detach", disk.path, "-force", "-quiet") }
        try files.copyItem(at: disk.appendingPathComponent("GlassEdge.app"), to: new)

        // Check the copy and not the disk, because the copy is what will run.
        guard isGenuine(new), let info = Bundle(url: new)?.infoDictionary,
              let newVersion = info["CFBundleShortVersionString"] as? String, newVersion.isNewer(than: version),
              let system = info["LSMinimumSystemVersion"] as? String, !system.isNewer(than: currentSystem)
        else { throw CocoaError(.fileReadCorruptFile) }
        _ = try files.replaceItemAt(app, withItemAt: new, options: .usingNewMetadataOnly)
    }

    /// Whether an app is GlassEdge, unchanged, and signed for download by the account that makes it.
    private nonisolated static func isGenuine(_ app: URL) -> Bool {
        let rule = """
            anchor apple generic and identifier "app.glassedge.mac" \
            and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = "R32HG2WL5G"
            """
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess, let requirement
        else { return false }
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }

    private nonisolated static var currentSystem: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    /// Two copies would both react to every slide, so the new one waits until this one is gone.
    nonisolated static func openAfterQuitting(_ app: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", "while /bin/kill -0 $0 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$1\" --args \(updatedArgument)",
            "\(ProcessInfo.processInfo.processIdentifier)", app.path,
        ]
        try process.run()
    }

    /// Tells the new version to show its panel, so that people see the update is done.
    nonisolated static let updatedArgument = "--updated"

    private nonisolated static func run(_ tool: String, _ arguments: String...) throws {
        let process = try Process.run(URL(fileURLWithPath: tool), arguments: arguments)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
    }
}

/// What GitHub says about the newest version.
private nonisolated struct Release: Decodable {
    struct Asset: Decodable {
        let name: String
        let browserDownloadUrl: URL
    }

    let tagName: String
    let assets: [Asset]

    var version: String { tagName.hasPrefix("v") ? String(tagName.dropFirst()) : tagName }
    var file: URL? { assets.first { $0.name == "GlassEdge.dmg" }?.browserDownloadUrl }

    @concurrent static func read(from url: URL, with session: URLSession) async throws -> Release {
        let (data, _) = try await session.data(from: url)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Release.self, from: data)
    }
}

private nonisolated extension String {
    /// Compares numbers as numbers, so 1.10.0 is newer than 1.9.0.
    func isNewer(than other: String) -> Bool { compare(other, options: .numeric) == .orderedDescending }
}
