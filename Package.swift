// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Filebin",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(url: "https://github.com/soffes/HotKey", from: "0.2.0")
    ],
    targets: [
        .executableTarget(
            name: "Filebin",
            dependencies: ["HotKey"]
        ),
    ]
)
