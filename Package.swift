// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Gom",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "GomCore"),
        .executableTarget(name: "Gom", dependencies: ["GomCore"]),
        .testTarget(name: "GomCoreTests", dependencies: ["GomCore"]),
    ]
)
