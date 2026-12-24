// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Beerbot",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "BeerbotCore"),
        .testTarget(name: "BeerbotCoreTests", dependencies: ["BeerbotCore"]),
    ]
)
