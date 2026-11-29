// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AuthBarCore",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "AuthBarCore", targets: ["AuthBarCore"]),
    ],
    targets: [
        .target(name: "AuthBarCore"),
        .testTarget(name: "AuthBarCoreTests", dependencies: ["AuthBarCore"]),
    ]
)
