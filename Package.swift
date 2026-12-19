// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BarbodakMigrationTool",
    platforms: [.macOS("15.0")],
    targets: [
        .target(name: "Migration"),
        .executableTarget(name: "BarbodakMigrationTool", dependencies: ["Migration"]),
        .testTarget(name: "MigrationTests", dependencies: ["Migration"]),
    ]
)
