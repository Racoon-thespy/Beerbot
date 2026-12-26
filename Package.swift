// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Beerbot",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift", from: "7.12.0"),
    ],
    targets: [
        .target(name: "BeerbotCore"),
        .target(name: "BeerbotStore", dependencies: ["BeerbotCore", .product(name: "GRDB", package: "GRDB.swift")]),
        .executableTarget(name: "Beerbot", dependencies: ["BeerbotCore", "BeerbotStore"]),
        .testTarget(name: "BeerbotCoreTests", dependencies: ["BeerbotCore"]),
        .testTarget(name: "BeerbotStoreTests", dependencies: ["BeerbotStore"]),
        .testTarget(name: "BeerbotTests", dependencies: ["Beerbot"]),
    ]
)
