// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SolatCore",
    platforms: [.macOS(.v15)],
    products: [.library(name: "SolatCore", targets: ["SolatCore"])],
    dependencies: [
        // Local checkout while SolatKit has no published remote. Switch to a URL dependency once it does.
        .package(name: "SolatKit", path: "../../../solatkit")
    ],
    targets: [
        .target(
            name: "SolatCore",
            dependencies: [.product(name: "SolatKit", package: "SolatKit")]
        ),
        .testTarget(name: "SolatCoreTests", dependencies: ["SolatCore"])
    ]
)
