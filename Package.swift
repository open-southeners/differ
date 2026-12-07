// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DifferKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DifferKit", targets: ["DifferKit"]),
    ],
    targets: [
        .target(name: "DifferKit"),
        .testTarget(name: "DifferKitTests", dependencies: ["DifferKit"]),
    ]
)
