import EngineInterface
import ExpressionCore

@testable import Graph
@testable import Plotting

/// Points made up for the tests of what draws them: those of y = x² − 2 as
/// the curve 1, and where it meets y = x, the curve 2.
enum MadePoints {
    private static let name = Name("x")!
    private static let zero = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
    private static let two = EngineResult(
        .init(.whole(WholeNumber(digits: "2", isNegative: true)!)), check: .symbolic)
    private static let rootTwo = Structure.operation(.sqrt, [.whole(WholeNumber(digits: "2")!)])
    /// √2 to thirty digits.
    private static let decimal = EngineResult.Form(
        .decimal(WholeNumber(digits: "141421356237309504880168872421")!, scale: 29), isApproximate: true)

    /// The root √2: its exact form, with its decimal, or the decimal alone.
    static func root(isExact: Bool = true) -> GraphPoint {
        let marked = MarkedPoint(
            found([.root]), on: [.init(1)], at: .init(across: 2.0.squareRoot(), height: 0))
        let solved = isExact ? marked.solved(as: found([.root], isExact: true), .roots) : marked
        return GraphPoint(solved ?? marked, on: [1], over: name, isApproximate: false)
    }

    /// What the engine gives of a point at √2 and the height 0.
    static func found(_ kinds: Set<CurvePoint.Kind>, isExact: Bool = false) -> CurvePoint {
        let exact = EngineResult(.init(rootTwo), otherForms: [decimal], check: .symbolic)
        return CurvePoint(kinds, across: isExact ? exact : EngineResult(decimal, check: .numeric), height: zero)
    }

    static let minimum = made([.minimum], across: zero, height: two, at: .init(across: 0, height: -2))
    /// One whose height is not known.
    static let unknown = made([.minimum], across: zero, height: nil, at: .init(across: 0, height: -2))
    static let meeting = made([.intersection], across: two, height: two, at: .init(across: -2, height: -2), on: [1, 2])

    static func made(
        _ kinds: Set<CurvePoint.Kind>, across: EngineResult, height: EngineResult?, at place: Curve.Point,
        on curves: [Int] = [1]
    ) -> GraphPoint {
        GraphPoint(
            MarkedPoint(CurvePoint(kinds, across: across, height: height), on: curves.map { .init($0) }, at: place),
            on: curves, over: name, isApproximate: false)
    }
}
