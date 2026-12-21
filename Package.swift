// swift-tools-version: 6.4
import PackageDescription

// The deployment target is ADR 0007's. Every target treats a warning as an
// error, so `make build` and `make test` fail on one.
let strict: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "Operand",
    platforms: [.iOS("27.1")],
    // The app target depends on this product.
    products: [.library(name: "ExpressionCore", targets: ["ExpressionCore"])],
    targets: [
        .target(name: "ExpressionCore", swiftSettings: strict),
        .testTarget(name: "ExpressionCoreTests", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .target(name: "MathLayout", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .testTarget(name: "MathLayoutTests", dependencies: ["MathLayout", "ExpressionCore"], swiftSettings: strict),
        .target(name: "Keypad", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .testTarget(name: "KeypadTests", dependencies: ["Keypad", "ExpressionCore"], swiftSettings: strict),
    ],
    swiftLanguageModes: [.v6]
)
