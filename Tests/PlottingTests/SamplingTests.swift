import EngineInterface
import Testing

@testable import Plotting

struct SamplingTests {
    @Test func theCurveOfASineIsOneRunThatStaysOnIt() async throws {
        let curve = try await ScriptedSampler.curve(upward: -1.5...1.5) { sine($0) }
        #expect(curve.runs.count == 1)
        let run = try #require(curve.runs.first)
        #expect(run.first?.across == -10 && run.last?.across == 10)
        for (left, right) in zip(run, run.dropFirst()) {
            #expect(left.across < right.across)
            // The middle of each piece is within a five-hundredth of the
            // window's height of the curve.
            #expect(abs((left.height + right.height) / 2 - sine((left.across + right.across) / 2)) < 3.0 / 500)
        }
    }

    @Test func aRunEndsWhereTheFunctionHasNoValue() async throws {
        let root = try await ScriptedSampler.curve { $0 < 0 ? nil : $0.squareRoot() }
        #expect(root.runs.count == 1)
        #expect(root.runs.first?.first == Curve.Point(across: 0, height: 0))
        #expect(root.runs.first?.last?.across == 10)
        // An end between two of the first samples is narrowed to.
        let moved = try await ScriptedSampler.curve { $0 < 1.0 / 3 ? nil : ($0 - 1.0 / 3).squareRoot() }
        let start = try #require(moved.runs.first?.first?.across)
        #expect(start >= 1.0 / 3 && start < 1.0 / 3 + 1e-8)
        // A hole in the middle parts the curve.
        let holed = try await ScriptedSampler.curve { abs($0) < 1 ? nil : $0 }
        #expect(holed.runs.count == 2)
        #expect(holed.runs.first?.last?.across == -1 && holed.runs.last?.first?.across == 1)
    }

    @Test func aFunctionWithNoValueAnywhereHasNoRun() async throws {
        #expect(try await ScriptedSampler.curve { _ in nil }.runs.isEmpty)
        #expect(try await ScriptedSampler.curve { _ in .nan }.runs.isEmpty)
        #expect(try await ScriptedSampler.curve { $0 == 0 ? .infinity : nil }.runs.isEmpty)
    }

    @Test func aFastWaveIsNotDrawnAsASlowOne() async throws {
        for speed in [50.0, 100.53, 200, 201.06, 402.12, 1_000] {
            let sampler = ScriptedSampler { sine(speed * $0) }
            let window = try #require(PlotWindow(across: -10...10, upward: -1.5...1.5))
            let curve = try await Curve.sampled(in: window) { await sampler.heights(at: $0) }
            let run = try #require(curve.runs.first)
            #expect(curve.runs.count == 1)
            // It turns at least a hundred times.
            let rising = zip(run, run.dropFirst()).map { $0.height < $1.height }
            #expect(zip(rising, rising.dropFirst()).count { $0 != $1 } > 100, "sin \(speed)x")
        }
    }

    @Test func theFirstPointsStayWhereTheyAreAsTheWindowPans() throws {
        let window = try #require(PlotWindow(across: -10...10, upward: -5...5))
        let points = Curve.firstPoints(in: window)
        let panned = Curve.firstPoints(in: window.panned(across: 1.23, upward: 0))
        #expect(points.contains(0) && panned.contains(0))
        let shared = Set(points.dropFirst().dropLast()).intersection(panned)
        #expect(shared.count > points.count * 9 / 10)
        for width in [1, 1.99, 2, 3, 1e-9, 1e250] {
            let points = Curve.firstPoints(in: try #require(PlotWindow(across: 0...width, upward: -5...5)))
            #expect((256...514).contains(points.count), "\(width)")
            #expect(zip(points, points.dropFirst()).allSatisfy { $0 < $1 })
        }
    }

    @Test func hugeAndTinyWindowsAreSampled() async throws {
        let wide = try await ScriptedSampler.curve(across: -1e200...1e200, upward: -1e200...1e200) { $0 }
        #expect(wide.runs.count == 1)
        let tiny = try await ScriptedSampler.curve(across: -1e-200...1e-200, upward: -1e-200...1e-200) { $0 }
        #expect(tiny.runs.count == 1)
        let overflowing = try await ScriptedSampler.curve(across: -1e200...1e200) { $0 * $0 }
        #expect(overflowing.runs.flatMap { $0 }.allSatisfy { $0.height.isFinite })
        let far = try await ScriptedSampler.curve(across: 1e15...1e15 + 1e6, upward: 0...2e15) { $0 }
        #expect(far.runs.count == 1)
    }

    @Test func theSameFunctionInTheSameWindowGivesTheSameCurve() async throws {
        let first = try await ScriptedSampler.curve { sine($0) / cosine($0) }
        let second = try await ScriptedSampler.curve { sine($0) / cosine($0) }
        #expect(first == second)
    }

    @Test func aCurveAsksForNoMoreThanItsMostPointsAndCalls() async throws {
        let window = try #require(PlotWindow(across: -100...100, upward: -5...5))
        let functions: [@Sendable (Double) -> Double?] = [
            { sine($0) / cosine($0) }, { sine(50 * $0) }, { 9 * sine(1e5 * $0) }, { $0.rounded(.down) },
            { $0 == 0 ? nil : sine(1 / $0) }, { 1 / (sine($0) * sine($0)) }, { sine($0 * $0 * $0) * $0 },
            { cosine(3 * $0) < 0 ? nil : 1 },
        ]
        for function in functions {
            let sampler = ScriptedSampler(function)
            _ = try await Curve.sampled(in: window) { await sampler.heights(at: $0) }
            #expect(await sampler.points <= Curve.maximumPoints)
            #expect(await sampler.calls <= Curve.maximumCalls)
        }
    }

    @Test func aSamplersFailureIsTheCurves() async throws {
        let window = try #require(PlotWindow(across: -1...1, upward: -1...1))
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await Curve.sampled(in: window) { _ throws(EngineError) in throw .failed(.couldNotDoThis) }
        }
        await #expect(throws: EngineError.superseded) {
            try await Curve.sampled(in: window) { _ throws(EngineError) in throw .superseded }
        }
        // A reply of another length says nothing of which point is which.
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await Curve.sampled(in: window) { points in Array(repeating: 1, count: points.count - 1) }
        }
    }

    @Test func aCancelledCurveAsksForNothingMore() async throws {
        let sampler = ScriptedSampler { 1 / $0 }
        let window = try #require(PlotWindow(across: -1...1.5, upward: -1...1))
        let sampling = Task {
            try await Curve.sampled(in: window) { points in
                withUnsafeCurrentTask { $0?.cancel() }
                return await sampler.heights(at: points)
            }
        }
        await #expect(throws: EngineError.cancelled) { try await sampling.value }
        #expect(await sampler.calls == 1)
    }
}
