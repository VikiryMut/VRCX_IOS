// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VRCXCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "VRCXCore", targets: ["VRCXCore"])
    ],
    targets: [
        .target(name: "VRCXCore"),
        .testTarget(name: "VRCXCoreTests", dependencies: ["VRCXCore"])
    ]
)
