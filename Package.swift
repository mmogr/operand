// swift-tools-version: 6.4
import PackageDescription

// The iOS deployment target is ADR 0007's. `make build` and `make test` build
// for the Mac, where the keypad's view needs SwiftUI's Grid (macOS 13) and
// its preview the #Preview macro (macOS 14). Every target treats a warning as
// an error, so `make build` and `make test` fail on one.
let strict: [SwiftSetting] = [.treatAllWarnings(as: .error)]

let package = Package(
    name: "Operand",
    platforms: [.iOS("27.1"), .macOS("14.0")],
    // The app target depends on AppUI, which composes the rest.
    products: [
        .library(name: "AppUI", targets: ["AppUI"]),
        // The app's engine target, SymPyEngine, builds on EngineHost, and its
        // tests run the contract in TestSupport.
        .library(name: "EngineHost", targets: ["EngineHost"]),
        // The app target reads and saves its worksheet through it.
        .library(name: "WorksheetStore", targets: ["WorksheetStore"]),
        // The app target marks its first frame through it.
        .library(name: "Intervals", targets: ["Intervals"]),
        .library(name: "TestSupport", targets: ["TestSupport"]),
    ],
    targets: [
        // The signposted intervals, which a debug build also writes to its log.
        .target(name: "Intervals", swiftSettings: strict),
        .testTarget(name: "IntervalsTests", dependencies: ["Intervals"], swiftSettings: strict),
        .target(name: "ExpressionCore", swiftSettings: strict),
        .testTarget(
            name: "ExpressionCoreTests", dependencies: ["ExpressionCore", "TestSupport"], swiftSettings: strict),
        .target(name: "MathLayout", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .testTarget(name: "MathLayoutTests", dependencies: ["MathLayout", "ExpressionCore"], swiftSettings: strict),
        .target(name: "Operations", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .testTarget(
            name: "OperationsTests", dependencies: ["Operations", "TestSupport", "ExpressionCore"],
            swiftSettings: strict),
        .target(name: "EngineInterface", dependencies: ["Operations", "ExpressionCore"], swiftSettings: strict),
        .testTarget(
            name: "EngineInterfaceTests",
            dependencies: ["EngineInterface", "TestSupport", "Operations", "ExpressionCore"],
            swiftSettings: strict),
        .target(
            name: "EngineHost", dependencies: ["EngineInterface", "Intervals"], swiftSettings: strict),
        .testTarget(
            name: "EngineHostTests", dependencies: ["EngineHost", "TestSupport", "EngineInterface"],
            swiftSettings: strict),
        // What the tests share, such as the scripted engine. Only a test
        // target depends on it.
        .target(
            name: "TestSupport", dependencies: ["EngineInterface", "Operations", "ExpressionCore"],
            path: "Tests/TestSupport",
            swiftSettings: strict),
        // `make fixtures` runs it, to write fixtures/expressions.json.
        .executableTarget(
            name: "FixtureWriter", dependencies: ["TestSupport"], path: "Tests/FixtureWriter", swiftSettings: strict),
        // `make icon` runs it, to write App/AppIcon.icon.
        .executableTarget(name: "IconWriter", path: "Tests/IconWriter", swiftSettings: strict),
        .target(
            name: "Worksheet", dependencies: ["EngineInterface", "Operations", "ExpressionCore"], swiftSettings: strict),
        .testTarget(
            name: "WorksheetTests",
            dependencies: ["Worksheet", "TestSupport", "EngineInterface", "Operations", "ExpressionCore"],
            swiftSettings: strict),
        .target(name: "WorksheetStore", dependencies: ["Worksheet"], swiftSettings: strict),
        .testTarget(
            name: "WorksheetStoreTests", dependencies: ["WorksheetStore", "Worksheet", "TestSupport"],
            swiftSettings: strict),
        .target(name: "Plotting", dependencies: ["EngineInterface", "ExpressionCore"], swiftSettings: strict),
        .testTarget(
            name: "PlottingTests", dependencies: ["Plotting", "EngineInterface", "ExpressionCore", "TestSupport"],
            swiftSettings: strict),
        .target(name: "Keypad", dependencies: ["ExpressionCore"], swiftSettings: strict),
        .testTarget(
            name: "KeypadTests", dependencies: ["Keypad", "TestSupport", "ExpressionCore"], swiftSettings: strict),
        .target(
            name: "Editor", dependencies: ["MathLayout", "ExpressionCore"],
            resources: [.copy("Resources/STIXTwoMath-Regular.otf"), .copy("Resources/OFL.txt")], swiftSettings: strict),
        .testTarget(
            name: "EditorTests", dependencies: ["Editor", "MathLayout", "ExpressionCore"], swiftSettings: strict),
        .target(
            name: "Graph", dependencies: ["Plotting", "EngineInterface", "ExpressionCore", "Intervals"],
            swiftSettings: strict),
        .testTarget(
            name: "GraphTests",
            dependencies: ["Graph", "Plotting", "EngineInterface", "ExpressionCore", "TestSupport"],
            swiftSettings: strict),
        .target(
            name: "AppUI",
            dependencies: [
                "Graph", "Editor", "Keypad", "Worksheet", "EngineInterface", "Operations", "MathLayout",
                "ExpressionCore",
            ],
            swiftSettings: strict),
        .testTarget(
            name: "AppUITests",
            dependencies: [
                "AppUI", "TestSupport", "Graph", "Editor", "Keypad", "Worksheet", "EngineInterface", "Operations",
                "MathLayout",
                "ExpressionCore",
            ],
            swiftSettings: strict),
    ],
    swiftLanguageModes: [.v6]
)
