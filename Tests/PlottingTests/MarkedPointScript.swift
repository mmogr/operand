import EngineInterface
import ExpressionCore
import TestSupport

@testable import Plotting

/// What the engine says of the points on y = x² − 2, for the tests of what
/// becomes of them.
enum Marks {
    static func whole(_ digits: String, isNegative: Bool = false) -> EngineResult {
        EngineResult(.init(.whole(WholeNumber(digits: digits, isNegative: isNegative)!)), check: .symbolic)
    }

    /// A decimal of thirty digits, `digits` over 10^29.
    static func form(_ digits: String, isNegative: Bool = false) -> EngineResult.Form {
        .init(
            .decimal(WholeNumber(digits: digits, isNegative: isNegative)!, scale: digits.count - 1),
            isApproximate: true)
    }

    static func decimal(_ digits: String, isNegative: Bool = false) -> EngineResult {
        EngineResult(form(digits, isNegative: isNegative), check: .numeric)
    }

    /// The root of a whole number, or its negative, with its decimal.
    static func surd(_ under: String, _ digits: String, isNegative: Bool = false) -> EngineResult {
        let root = Structure.operation(.sqrt, [.whole(WholeNumber(digits: under)!)])
        let minus = Structure.whole(WholeNumber(digits: "1", isNegative: true)!)
        return EngineResult(
            .init(isNegative ? .operation(.mul, [minus, root]) : root),
            otherForms: [form(digits, isNegative: isNegative)], check: .symbolic)
    }

    static let rootValue = 2.0.squareRoot()
    static let rootTwo = "141421356237309504880168872421"
    static let least = CurvePoint([.minimum], across: whole("0"), height: whole("2", isNegative: true))
    static func root(isNegative: Bool = false) -> CurvePoint {
        CurvePoint([.root], across: decimal(rootTwo, isNegative: isNegative), height: whole("0"))
    }
    static func exactRoot(isNegative: Bool = false) -> CurvePoint {
        CurvePoint([.root], across: surd("2", rootTwo, isNegative: isNegative), height: whole("0"))
    }

    /// A point there is on a curve: what the engine gives of it, and its
    /// exact form, if there is one.
    struct Truth {
        let point: CurvePoint
        var exact: CurvePoint?
    }

    static let parabola = [
        Truth(point: root(isNegative: true), exact: exactRoot(isNegative: true)), Truth(point: least),
        Truth(point: root(), exact: exactRoot()),
    ]

    /// An engine that gives those of `points` that are in the places asked
    /// for, and holds each request for the exact forms of what is in `holds`.
    static func engine(
        _ points: [Truth], holds: Set<PointsRequest.Solving> = [],
        _ curve: @escaping @Sendable (Double) -> Double? = { $0 * $0 - 2 }
    ) -> ScriptedEngine {
        ScriptedEngine(
            curve: curve, holdsPoints: { $0.solving.map(holds.contains) ?? false },
            points: { request in
                let here = points.filter { point in
                    point.point.across.value.map { value in request.places.contains { $0.contains(value) } } ?? false
                }
                let found = here.compactMap { point -> CurvePoint? in
                    guard let solving = request.solving else { return point.point }
                    let isTurn = !point.point.kinds.isDisjoint(with: [.minimum, .maximum])
                    guard solving == .turns ? isTurn : point.point.kinds.contains(.root) else { return nil }
                    return point.exact ?? point.point
                }
                return .found(FoundPoints(found, looked: request.places.count))
            })
    }

    /// How many times the engine began on exact forms.
    static func solvings(_ engine: ScriptedEngine) async -> Int {
        await engine.events.compactMap(solved).count
    }

    /// Returns once the engine has begun on exact forms so many times.
    static func waitForSolvings(_ count: Int, _ engine: ScriptedEngine) async throws {
        while await solvings(engine) < count {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// Lets the requests go that the engine held and was told to stop, once
    /// it has been: a marking may end before the engine knows of the stop. One
    /// asked again is not held then.
    static func releaseStopped(_ engine: ScriptedEngine) async throws {
        while true {
            let stopped = await engine.events.compactMap { event -> PointsRequest? in
                if case .stoppedPoints(let held) = event { held } else { nil }
            }
            for request in stopped { await engine.release(request) }
            guard stopped.isEmpty else { return }
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// The request for exact forms that an event is of.
    static func solved(_ event: ScriptedEngine.Event) -> PointsRequest? {
        if case .beganPoints(let asked) = event, asked.solving != nil { asked } else { nil }
    }
}

/// What was found of a curve, or of two: first by `mark` or `meet`, and then
/// each time `solve` gave it.
actor Updates<Found: Sendable> {
    private(set) var all: [Found] = []

    func add(_ found: Found) { all.append(found) }
}
