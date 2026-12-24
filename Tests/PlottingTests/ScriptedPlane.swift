@testable import Plotting

/// An expression in x and y as a Swift function, sampled as the engine's are,
/// and what it is asked.
actor ScriptedPlane {
    typealias Function = @Sendable (Double, Double) -> Double?

    private(set) var places = 0
    private(set) var calls: [Int] = []
    private let function: Function

    init(_ function: @escaping Function) {
        self.function = function
    }

    func values(at places: [Curve.Point]) -> [Double?] {
        self.places += places.count
        calls.append(places.count)
        return places.map { function($0.across, $0.height) }
    }

    /// What is drawn of where `function` is 0, and below it if it `fills`. Its
    /// sampler lets go of the thread as an engine's does, or the tests that
    /// draw for seconds hold every thread there is, and one that waits its turn
    /// for each step runs out of time.
    static func curve(
        across: ClosedRange<Double> = -5...5, upward: ClosedRange<Double> = -4...4, _ pass: PlaneCurve.Pass = .fine,
        fills: Bool = false, _ function: @escaping Function
    ) async throws -> PlaneCurve {
        guard let window = PlotWindow(across: across, upward: upward) else { throw ScriptedSampler.NoWindow() }
        return try await PlaneCurve.sampled(in: window, pass, fills: fills) { places in
            await Task.yield()
            return places.map { function($0.across, $0.height) }
        }
    }
}

extension PlaneCurve {
    /// Each two points of a run that are joined.
    var segments: [(start: Curve.Point, end: Curve.Point)] {
        runs.flatMap { run in zip(run, run.dropFirst()).map { (start: $0, end: $1) } }
    }

    /// The lines of `value` each run crosses, given a place's coordinate.
    func crosses(_ line: Double, _ coordinate: (Curve.Point) -> Double) -> Bool {
        segments.contains { (coordinate($0.start) < line) != (coordinate($0.end) < line) }
    }

    /// How many times the outlines go round a place, against the clock.
    func winding(about place: Curve.Point) -> Int {
        var turns = 0
        for loop in region {
            for (start, end) in zip(loop, loop.dropFirst() + loop.prefix(1)) {
                let side =
                    (end.across - start.across) * (place.height - start.height)
                    - (place.across - start.across) * (end.height - start.height)
                if start.height <= place.height, end.height > place.height, side > 0 { turns += 1 }
                if start.height > place.height, end.height <= place.height, side < 0 { turns -= 1 }
            }
        }
        return turns
    }

    /// The area of the region: what its outlines go round, less its holes.
    var area: Double {
        region.reduce(0) { total, loop in
            zip(loop, loop.dropFirst() + loop.prefix(1)).reduce(total) { total, edge in
                total + (edge.0.across * edge.1.height - edge.1.across * edge.0.height) / 2
            }
        }
    }
}
