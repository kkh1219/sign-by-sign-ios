// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SignBySignCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "SignBySignCore", targets: ["SignBySignCore"])
    ],
    targets: [
        .target(name: "SignBySignCore"),
        .testTarget(name: "SignBySignCoreTests", dependencies: ["SignBySignCore"])
    ]
)
