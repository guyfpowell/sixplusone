// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SixPlusOneEngine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SixPlusOneEngine", targets: ["SixPlusOneEngine"])
    ],
    targets: [
        .target(name: "SixPlusOneEngine"),
        .testTarget(name: "SixPlusOneEngineTests", dependencies: ["SixPlusOneEngine"]),
    ]
)
