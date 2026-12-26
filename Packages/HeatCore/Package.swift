// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "HeatCore",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "HeatCore", targets: ["HeatCore"])],
    targets: [
        .target(name: "HeatCore"),
        .testTarget(name: "HeatCoreTests", dependencies: ["HeatCore"]),
    ]
)
