// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SignBySignCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "SignBySignCore", targets: ["SignBySignCore"]),
        .library(name: "SignBySignPersistence", targets: ["SignBySignPersistence"]),
        .library(name: "SignBySignContent", targets: ["SignBySignContent"])
    ],
    targets: [
        .target(name: "SignBySignCore"),
        .target(name: "SignBySignPersistence", dependencies: ["SignBySignCore"]),
        .target(name: "SignBySignContent", dependencies: ["SignBySignCore"], resources: [.copy("Resources")]),
        .testTarget(name: "SignBySignCoreTests", dependencies: ["SignBySignCore"]),
        .testTarget(name: "SignBySignPersistenceTests", dependencies: ["SignBySignCore", "SignBySignPersistence"]),
        .testTarget(name: "SignBySignContentTests", dependencies: ["SignBySignCore", "SignBySignContent"]),
        .executableTarget(name: "ValidateContent", dependencies: ["SignBySignContent"])
    ]
)
