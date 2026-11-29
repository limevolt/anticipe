// swift-tools-version: 6.0
// Moteur d'Anticipe : horaires, missions et règles.
// Swift pur, sans framework Apple : il se compile et se teste aussi sous Linux.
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
