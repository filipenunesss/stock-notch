// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StockNotchKit",
    platforms: [.macOS(.v14)],
    products: [.library(name: "StockNotchKit", targets: ["StockNotchKit"])],
    targets: [
        .target(name: "StockNotchKit"),
        .testTarget(name: "StockNotchKitTests", dependencies: ["StockNotchKit"]),
    ]
)
