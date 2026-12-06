// swift-tools-version:5.9
import PackageDescription

// Photo food log core: nutrition math, the bundled USDA-based food table, label → food matching, the
// on-device meal store, and the `FoodRecognizer` seam. Foundation-only except the Vision recognizer
// (guarded by `canImport(Vision)`), so `swift test` runs headless on macOS with no app host.
let package = Package(
    name: "FoodLog",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "FoodLog", targets: ["FoodLog"])],
    targets: [
        .target(name: "FoodLog", resources: [.process("Resources")]),
        .testTarget(name: "FoodLogTests", dependencies: ["FoodLog"]),
    ]
)
