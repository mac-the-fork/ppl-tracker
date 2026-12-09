// swift-tools-version: 6.0
import PackageDescription

// Program engine and domain logic. No UI, no persistence, so it can be
// tested quickly with `swift test` on the Mac.
let package = Package(
    name: "PPLCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PPLCore", targets: ["PPLCore"]),
    ],
    targets: [
        .target(name: "PPLCore"),
        .testTarget(name: "PPLCoreTests", dependencies: ["PPLCore"]),
    ]
)
