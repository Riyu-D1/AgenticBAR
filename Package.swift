// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AgenticBAR",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "AgenticBAR", targets: ["AgenticBAR"])
    ],
    dependencies: [
        // Xcode Command Line Tools do not ship XCTest. Swift Testing is the
        // maintained SwiftPM-native test framework and is pinned explicitly.
        .package(url: "https://github.com/swiftlang/swift-testing", exact: "6.2.4")
    ],
    targets: [
        .target(name: "AgenticBARCore"),
        .executableTarget(
            name: "AgenticBAR",
            dependencies: ["AgenticBARCore"]
        ),
        .testTarget(
            name: "AgenticBARCoreTests",
            dependencies: [
                "AgenticBARCore",
                .product(name: "Testing", package: "swift-testing")
            ]
        )
    ]
)
