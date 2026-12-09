// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OpenClip",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "OpenClip", path: "Sources/OpenClip"),
    ]
)
