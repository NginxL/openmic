// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "OpenMic",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "OpenMic", path: "Sources/OpenMic"),
        .testTarget(name: "OpenMicTests", dependencies: ["OpenMic"], path: "Tests/OpenMicTests"),
    ]
)
