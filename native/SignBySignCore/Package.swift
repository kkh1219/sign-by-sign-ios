// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SignBySignCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "SignBySignCore", targets: ["SignBySignCore"]),
        .library(name: "SignBySignPersistence", targets: ["SignBySignPersistence"])
    ],
    targets: [
        .target(name: "SignBySignCore"),
        .target(name: "SignBySignPersistence", dependencies: ["SignBySignCore"]),
        .testTarget(name: "SignBySignCoreTests", dependencies: ["SignBySignCore"]),
        .testTarget(name: "SignBySignPersistenceTests", dependencies: ["SignBySignCore", "SignBySignPersistence"])
    ]
)
