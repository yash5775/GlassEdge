// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EdgeKit",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "EdgeKit", targets: ["EdgeKit"]),
        .library(name: "CMultitouch", targets: ["CMultitouch"]),
    ],
    targets: [
        .target(name: "CMultitouch"),
        .target(name: "EdgeKit"),
        .testTarget(name: "EdgeKitTests", dependencies: ["EdgeKit", "CMultitouch"]),
    ]
)
