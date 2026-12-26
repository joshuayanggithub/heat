// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "figure-shot", platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/HeatCore")],
    targets: [.executableTarget(name: "figure-shot", dependencies: ["HeatCore"])])
