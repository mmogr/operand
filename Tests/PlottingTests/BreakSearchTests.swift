import Testing

@testable import Plotting

/// Where a curve breaks, and where one that is only steep does not.
struct BreakSearchTests {
    private typealias Function = @Sendable (Double) -> Double?

    @Test func aReciprocalHasTwoRunsAboutEachOfSixPoles() async throws {
        for pole in [0, 1.0 / 3, 0.062_499, .pi, -9.99, 9.876_543_21] {
            let curve = try await ScriptedSampler.curve { $0 == pole ? nil : 1 / ($0 - pole) }
            #expect(curve.runs.count == 2, "1/(x - \(pole))")
            try expectBreak(in: curve, at: pole)
            // Each side runs on off the screen, on its own side.
            #expect(try #require(curve.runs.first?.last?.height) < -5)
            #expect(try #require(curve.runs.last?.first?.height) > 5)
        }
    }

    @Test func aPoleWithBothSidesUpBreaks() async throws {
        for pole in [0, 1.0 / 3, .pi] {
            for power in [2, 4] {
                let curve = try await ScriptedSampler.curve { value in
                    value == pole ? nil : (0..<power).reduce(1) { product, _ in product / (value - pole) }
                }
                #expect(curve.runs.count == 2, "1/(x - \(pole))^\(power)")
                try expectBreak(in: curve, at: pole)
            }
        }
        let root = try await ScriptedSampler.curve { 1 / abs($0 - .pi).squareRoot() }
        #expect(root.runs.count == 2)
    }

    @Test func aTangentBreaksAtEachAsymptoteIn96Windows() async throws {
        for half in [0.5, 10, 33, 47, 58, 70, 95, 100] {
            for shift in 0..<12 {
                let middle = Double(shift) * 0.37
                try await expectTangent(in: middle - half...middle + half)
            }
        }
    }

    /// A tangent in `span` has a break at each half turn from a quarter turn,
    /// and at no other place.
    private func expectTangent(in span: ClosedRange<Double>) async throws {
        let curve = try await ScriptedSampler.curve(across: span) { sine($0) / cosine($0) }
        let poles = (-50...50).map { (Double($0) + 0.5) * .pi }.filter(span.contains)
        #expect(curve.runs.count == poles.count + 1, "tan over \(span)")
        for (runs, pole) in zip(zip(curve.runs, curve.runs.dropFirst()), poles) {
            let (before, after) = (try #require(runs.0.last), try #require(runs.1.first))
            #expect(before.across < pole && pole < after.across)
            #expect(before.height > 5 && after.height < -5)
        }
    }

    @Test func aJumpBreaksAndEachSideIsLevelToIt() async throws {
        let sign = try await ScriptedSampler.curve { $0 == 0 ? nil : abs($0) / $0 }
        #expect(sign.runs.count == 2)
        #expect(
            sign.runs.first?.allSatisfy { $0.height == -1 } == true
                && sign.runs.last?.allSatisfy { $0.height == 1 } == true)
        let steps = try await ScriptedSampler.curve { $0.rounded(.down) }
        #expect(steps.runs.count == 20)
        for run in steps.runs { #expect(Set(run.map(\.height)).count == 1) }
        let saw = try await ScriptedSampler.curve { $0 - $0.rounded(.down) }
        #expect(saw.runs.count == 20)
        #expect(try await ScriptedSampler.curve { $0 < 1.0 / 3 ? 1 : 1.05 }.runs.count == 2)
        // One that lands off the screen, where a sample beside it looks like
        // the top of a pole, is parted where it is.
        let high = try await ScriptedSampler.curve { sine(3.7 * $0) + ($0 < 3.76 ? 0 : 8.6) }
        #expect(high.runs.count == 2)
        try expectBreak(in: high, at: 3.76)
        let many = try await ScriptedSampler.curve(across: -100...100, upward: -100...100) { $0.rounded(.down) }
        #expect(many.runs.count == 200)
    }

    @Test func aFunctionThatStopsAtAPointStartsThere() async throws {
        let logarithm = try await ScriptedSampler.curve { $0 <= 0 ? nil : PlottingTests.logarithm($0) }
        #expect(logarithm.runs.count == 1)
        let first = try #require(logarithm.runs.first?.first)
        #expect(first.across > 0 && first.across < 1e-8 && first.height < -5)
        // x^x also has a value at each negative whole number, alone.
        let power = try await ScriptedSampler.curve { value in
            if value < 0 {
                return value == value.rounded() ? exponential(value * PlottingTests.logarithm(-value)) : nil
            }
            return value == 0 ? 1 : exponential(value * PlottingTests.logarithm(value))
        }
        #expect(power.runs.count == 1)
        #expect(power.runs.first?.first == Curve.Point(across: 0, height: 1))
    }

    @Test func aWaveThatCrowdsTogetherBreaksOnlyWhereItHasNoValue() async throws {
        for half in [0.1, 1, 10] {
            let curve = try await ScriptedSampler.curve(across: -half...half, upward: -2...2) {
                $0 == 0 ? nil : sine(1 / $0)
            }
            #expect(curve.runs.count == 2)
            try expectBreak(in: curve, at: 0)
        }
    }

    @Test func aSteepButContinuousCurveIsOneRun() async throws {
        let functions: [(String, Function)] = [
            ("e^(20x)", { exponential(20 * $0) }),
            ("atan(1000x)", { arctangent(1_000 * $0) }),
            ("atan(1e6 (x - 0.1))", { arctangent(1e6 * ($0 - 0.1)) }),
            ("x/(x² + 1e-6)", { ($0 - 0.7) / (($0 - 0.7) * ($0 - 0.7) + 1e-6) }),
            ("1/(x² + 1e-6)", { 1 / (($0 - 0.7) * ($0 - 0.7) + 1e-6) }),
            ("1/(x² + 1e-9)", { 1 / (($0 - .pi) * ($0 - .pi) + 1e-9) }),
            ("√|x|", { abs($0 - 0.7).squareRoot() * ($0 < 0.7 ? -1 : 1) }),
            ("x³", { $0 * $0 * $0 }), ("|x|", { abs($0 - 0.7) }), ("1000x", { 1_000 * $0 }),
            ("sin 50x", { sine(50 * $0) }), ("100 sin 50x", { 100 * sine(50 * $0) }),
            ("9 sin 1e5x", { 9 * sine(1e5 * $0) }), ("x sin x³", { $0 * sine($0 * $0 * $0) }),
        ]
        for (name, function) in functions {
            for (across, upward) in [(10.0, 5.0), (10, 2), (1, 5), (1_000, 5), (10, 0.01)] {
                let curve = try await ScriptedSampler.curve(
                    across: -across...across, upward: -upward...upward, function)
                let run = try #require(curve.runs.first)
                #expect(curve.runs.count == 1, "\(name) over ±\(across), ±\(upward)")
                #expect(run.first?.across == -across)
            }
        }
    }

    @Test func aSineWaveHoweverFastIsOneRun() async throws {
        for step in 0..<150 {
            let speed = 5 * exponential(Double(step) * 0.11)
            for height in [0.01, 0.8, 5] {
                let curve = try await ScriptedSampler.curve(upward: -height...height) { sine(speed * $0 + 1) }
                #expect(curve.runs.count == 1, "sin(\(speed)x + 1) over ±\(height)")
            }
        }
    }

    /// The curve is parted about `place`, by less than a millionth.
    private func expectBreak(in curve: Curve, at place: Double) throws {
        let gap = zip(curve.runs, curve.runs.dropFirst()).compactMap { left, right in
            left.last.flatMap { last in right.first.map { (last.across, $0.across) } }
        }.first { $0.0 <= place && place <= $0.1 }
        let found = try #require(gap)
        #expect(found.1 - found.0 < 1e-6)
    }
}
