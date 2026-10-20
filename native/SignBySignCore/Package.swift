// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SignBySignCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "SignBySignCore", targets: ["SignBySignCore"]),
        .library(name: "SignBySignPersistence", targets: ["SignBySignPersistence"]),
        .library(name: "SignBySignNetwork", targets: ["SignBySignNetwork"]),
        .library(name: "SignBySignVision", targets: ["SignBySignVision"]),
        .library(name: "SignBySignContent", targets: ["SignBySignContent"]),
        .library(name: "SignBySignDesignSystem", targets: ["SignBySignDesignSystem"])
    ],
    targets: [
        .target(name: "SignBySignCore"),
        .target(name: "SignBySignPersistence", dependencies: ["SignBySignCore"]),
        .target(name: "SignBySignNetwork", dependencies: ["SignBySignCore"]),
        .target(name: "SignBySignVision", dependencies: ["SignBySignCore"]),
        .target(name: "SignBySignContent", dependencies: ["SignBySignCore"], resources: [.copy("Resources")]),
        .target(name: "SignBySignDesignSystem", dependencies: ["SignBySignCore"]),
        .testTarget(name: "SignBySignCoreTests", dependencies: ["SignBySignCore"]),
        .testTarget(name: "SignBySignPersistenceTests", dependencies: ["SignBySignCore", "SignBySignPersistence"]),
        .testTarget(name: "SignBySignNetworkTests", dependencies: ["SignBySignCore", "SignBySignNetwork"]),
        .testTarget(name: "SignBySignVisionTests", dependencies: ["SignBySignCore", "SignBySignVision"]),
        .testTarget(name: "SignBySignContentTests", dependencies: ["SignBySignCore", "SignBySignContent"]),
        .testTarget(name: "SignBySignDesignSystemTests", dependencies: ["SignBySignCore", "SignBySignDesignSystem"]),
        .executableTarget(name: "ValidateContent", dependencies: ["SignBySignContent"])
    ]
)
