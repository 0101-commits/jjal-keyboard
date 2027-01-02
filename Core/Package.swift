// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "JjalCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "JjalCore", targets: ["JjalCore"])],
    targets: [
        .target(name: "JjalCore"),
        .testTarget(name: "JjalCoreTests", dependencies: ["JjalCore"]),
    ]
)
