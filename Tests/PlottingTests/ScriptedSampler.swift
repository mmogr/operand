@testable import Plotting

/// A sampler over a Swift function, which counts what it is asked.
actor ScriptedSampler {
    private(set) var points = 0
    private(set) var calls = 0
    private let function: @Sendable (Double) -> Double?

    init(_ function: @escaping @Sendable (Double) -> Double?) {
        self.function = function
    }

    func heights(at points: [Double]) -> [Double?] {
        self.points += points.count
        calls += 1
        return points.map(function)
    }

    /// The curve of `function` over `x` and `y`, by a sampler that lets go of
    /// the thread as an engine's does (`ScriptedPlane.curve`).
    static func curve(
        across: ClosedRange<Double> = -10...10, upward: ClosedRange<Double> = -5...5,
        _ function: @escaping @Sendable (Double) -> Double?
    ) async throws -> Curve {
        guard let window = PlotWindow(across: across, upward: upward) else { throw NoWindow() }
        return try await Curve.sampled(in: window) { points in
            await Task.yield()
            return points.map(function)
        }
    }

    struct NoWindow: Error {}
}
