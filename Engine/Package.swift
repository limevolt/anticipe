// swift-tools-version: 6.0
// Anticipe engine: shifts, missions and rules.
// Pure Swift with no Apple framework, so it also builds and runs its tests on Linux.
import PackageDescription

let package = Package(
    name: "AnticipeEngine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AnticipeEngine", targets: ["AnticipeEngine"]),
    ],
    targets: [
        .target(name: "AnticipeEngine"),
        .testTarget(name: "AnticipeEngineTests", dependencies: ["AnticipeEngine"]),
    ]
)
