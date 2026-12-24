import EngineInterface
import Testing

@testable import Plotting

/// Where an inequality in x and y holds, and what a curve or a region costs.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct ImplicitRegionTests {
    private static let functions: [(name: String, function: ScriptedPlane.Function)] = [
        ("y < x + 1", { $1 - $0 - 1 }), ("x² + y² < 4", { $0 * $0 + $1 * $1 - 4 }),
        (
            "1 < x² + y² < 9",
            { across, height in (across * across + height * height - 1) * (across * across + height * height - 9) }
        ), ("x² < y²", { $0 * $0 - $1 * $1 }),
        ("y < 1/x", { $0 == 0 ? nil : $1 - 1 / $0 }), ("x/y < 1", { $1 == 0 ? nil : $0 / $1 - 1 }),
        ("|x|/x < y", { $0 == 0 ? nil : ($0 < 0 ? -1 : 1) - $1 }), ("y < ln x", { $0 <= 0 ? nil : $1 - logarithm($0) }),
        ("y < ⌊x⌋", { $1 - $0.rounded(.down) }), ("sin x < sin y", { sine($0) - sine($1) }),
        ("x³ + y³ < 3xy", { $0 * $0 * $0 + $1 * $1 * $1 - 3 * $0 * $1 }),
        ("√x < y", { $0 < 0 ? nil : $0.squareRoot() - $1 }), ("−1 < 0", { _, _ in -1 }), ("1 < 0", { _, _ in 1 }),
    ]

    /// At 2,501 places across the window, but for those within a fifth of a
    /// coarse cell of an edge.
    @Test func aPlaceIsInTheRegionWhereTheInequalityHoldsAndNowhereElse() async throws {
        for (name, function) in Self.functions {
            for (pass, near) in [(PlaneCurve.Pass.coarse, 0.13), (.fine, 0.04)] {
                let curve = try await ScriptedPlane.curve(pass, fills: true, function)
                #expect(curve.isWhole, "\(name)")
                var compared = 0
                for row in 0..<41 {
                    for column in 0..<61 {
                        let (across, height) = (-4.97 + Double(column) * 0.1637, -3.97 + Double(row) * 0.1961)
                        let kinds = [(0, 0), (near, 0), (-near, 0), (0, near), (0, -near)].map { right, above in
                            function(across + right, height + above).map { $0 < 0 }
                        }
                        guard Set(kinds).count == 1 else { continue }
                        compared += 1
                        let expected = kinds[0] == true ? 1 : 0
                        let place = Curve.Point(across: across, height: height)
                        #expect(curve.winding(about: place) == expected, "\(name) \(pass) at \(across), \(height)")
                    }
                }
                #expect(compared > 1_500, "\(name)")
            }
        }
    }

    @Test func aRegionsAreaIsThatOfWhatItSays() async throws {
        let disc = try await ScriptedPlane.curve(fills: true) { $0 * $0 + $1 * $1 - 4 }
        #expect(abs(disc.area - 4 * .pi) < 0.01 && disc.region.count == 1)
        // A ring is an outline and a hole.
        let ring = try await ScriptedPlane.curve(fills: true) { across, height in
            (across * across + height * height - 1) * (across * across + height * height - 9)
        }
        #expect(abs(ring.area - 8 * .pi) < 0.02 && ring.region.count == 2)
    }

    /// So the fill has no gap at the line, and the line none at the fill. Both
    /// parts of a crossing, as of x³ + y³ = 3xy at 0, are closed through one
    /// point of one of its lines, so the other has a point that is no corner.
    @Test func aRegionRunsAlongTheCurveByTheCurvesOwnPoints() async throws {
        for (name, function) in Self.functions {
            let curve = try await ScriptedPlane.curve(.fine, fills: true, function)
            let alone = try await ScriptedPlane.curve(.fine, function)
            #expect(curve.runs == alone.runs && alone.region.isEmpty, "\(name)")
            let corners = Set(curve.region.joined())
            let others = curve.runs.joined().count { !corners.contains($0) }
            #expect(others == 0 || others == 1 && name == "x³ + y³ < 3xy", "\(name)")
            for loop in curve.region { #expect(loop.count > 2 && Set(loop).count > 2, "\(name)") }
        }
    }

    /// The edge of a region at a pole is no part of the curve.
    @Test func aRegionEndsAtABreakAndTheCurveDoesNotRunAlongIt() async throws {
        let curve = try await ScriptedPlane.curve(fills: true) { $0 == 0 ? nil : $1 - 1 / $0 }
        #expect(curve.region.joined().contains { abs($0.across) < 1e-3 })
        #expect(!curve.runs.joined().contains { abs($0.across) < 0.1 })
    }

    @Test func aRegionReachesTheEndOfTheDomainAndNoFurther() async throws {
        let functions: [ScriptedPlane.Function] = [
            { $0 < 0 ? nil : $0.squareRoot() - $1 }, { $0 <= 0 ? nil : logarithm($0) - $1 },
        ]
        for function in functions {
            let corners = try await ScriptedPlane.curve(.fine, fills: true, function).region.joined()
            #expect(corners.allSatisfy { function($0.across, $0.height) != nil })
            #expect(try #require(corners.map { $0.across }.min()) < 0.001)
        }
    }

    @Test func aPassAsksForNoMoreThanItsMostPlacesAndCalls() async throws {
        let hard: [ScriptedPlane.Function] = [
            { sine(40 * $0 * $1) }, { sine(1e6 * $0) + sine(1e6 * $1) },
            { across, height in
                (across + height) * (across + height) - across * across - 2 * across * height - height * height
            }, { $0 == 0 ? nil : $1 - sine(1 / $0) },
            { across, height in sine(97 * across * height) < 0 ? nil : sine(31 * across) },
            { sine($0 * $0 + $1 * $1) * 1e300 },
            { across, height in 1 / sine(7 * across * height) },
        ]
        for function in Self.functions.map(\.function) + hard {
            for (pass, most, mostCalls) in [(PlaneCurve.Pass.coarse, 36_225, 53), (.fine, 100_225, 149)] {
                #expect(pass.maximumPoints == most && pass.maximumCalls == mostCalls)
                let plane = ScriptedPlane(function)
                let window = try #require(PlotWindow(across: -5...5, upward: -4...4))
                let curve = try await PlaneCurve.sampled(in: window, pass, fills: true) { await plane.values(at: $0) }
                #expect(await plane.places <= most)
                #expect(await plane.calls.count <= mostCalls)
                #expect(await plane.calls.allSatisfy { $0 <= HeightsRequest.maximumPoints })
                let again = try await ScriptedPlane.curve(pass, fills: true, function)
                #expect(again == curve)
            }
        }
    }

    /// The lattice's steps are 5 turns of these waves, so its corners alone would
    /// have them for slow ones. The last is on one side of 0 at 97 places in 100.
    @Test func aWaveFasterThanTheLatticeIsNotDrawnAsASlowerOne() async throws {
        let waves: [ScriptedPlane.Function] = [
            { sine($0) - sine($1) }, { cosine($0) + cosine($1) - 1 }, { sine($0) * cosine($1) },
            { sine(0.7 * $0 + 1.3 * $1) - 0.5 }, { cosine($0) + cosine($1) - 1.8 },
        ]
        for wave in waves {
            for (half, shift) in [(800.0, 0.0), (800, 13), (1000, 0), (3000, 71), (200, 3)] {
                for pass in [PlaneCurve.Pass.coarse, .fine] {
                    let curve = try await ScriptedPlane.curve(
                        across: shift - half...shift + half, upward: -half * 0.8...half * 0.8, pass, fills: true, wave)
                    #expect(curve == PlaneCurve(runs: [], region: [], isWhole: false), "\(half) \(shift) \(pass)")
                }
            }
        }
    }

    /// Loops of radius 0.14 about every place where both are whole turns, 6.28
    /// apart: too few of the places looked at fall in one to tell that most are
    /// not seen. What is drawn is in one of them, and goes to no other.
    @Test func ofLoopsFarSmallerThanACellSomeAreDrawnWhereTheyAre() async throws {
        for (half, shift) in [(800.0, 0.0), (800, 13), (1000, 0)] {
            for pass in [PlaneCurve.Pass.coarse, .fine] {
                let curve = try await ScriptedPlane.curve(
                    across: shift - half...shift + half, upward: -half * 0.8...half * 0.8, pass
                ) { cosine($0) + cosine($1) - 1.99 }
                #expect(curve.isWhole && !curve.runs.isEmpty, "\(half) \(shift) \(pass)")
                for run in curve.runs {
                    let turns = Set(
                        run.map {
                            Curve.Point(
                                across: ($0.across / (2 * .pi)).rounded(), height: ($0.height / (2 * .pi)).rounded())
                        })
                    let turn = try #require(turns.first)
                    #expect(turns.count == 1)
                    for point in run {
                        let (across, height) = (
                            point.across - turn.across * 2 * .pi, point.height - turn.height * 2 * .pi
                        )
                        #expect(abs((across * across + height * height).squareRoot() - 0.1415) < 0.001, "\(point)")
                    }
                }
            }
        }
    }

    /// Loops 6.28 apart in windows wide enough for the places at which the
    /// coarse one sees some of them to be of a slower wave, and for the fine one
    /// not to have the places to look in every cell for them.
    @Test func loopsAPassSeesTooFewOfAreNotDrawn() async throws {
        for (half, across, height, pass) in [
            (794.3282, -133.5818, 228.9665, PlaneCurve.Pass.coarse), (1359.3564, 389.124, -117.7169, .coarse),
            (121.1528, -5.9569, 16.5197, .fine), (121.1528, -15.619, -14.0497, .fine), (100, 0, 0, .fine),
        ] {
            let loops = try await ScriptedPlane.curve(
                across: across - half...across + half, upward: height - half * 0.8...height + half * 0.8, pass
            ) { cosine($0) + cosine($1) - 1 }
            #expect(loops == PlaneCurve(runs: [], region: [], isWhole: false), "\(half) \(across)")
        }
    }

    /// A wave too fast for the cells is not drawn as some other curve.
    @Test func whatIsTooCloseTogetherIsNotDrawnAndIsSaidNotToBeWhole() async throws {
        for pass in [PlaneCurve.Pass.coarse, .fine] {
            let curve = try await ScriptedPlane.curve(across: -20...20, upward: -20...20, pass, fills: true) {
                sine($0 * $1) - 0.5
            }
            #expect(curve == PlaneCurve(runs: [], region: [], isWhole: false))
        }
        // A wave that is slow in the middle of the window and too fast at its
        // sides.
        for pass in [PlaneCurve.Pass.coarse, .fine] {
            let curve = try await ScriptedPlane.curve(across: -10...10, upward: -8...8, pass) { across, _ in
                sine(across * across) - 0.2
            }
            #expect(curve == PlaneCurve(runs: [], region: [], isWhole: false))
        }
    }

    /// The lines of the last are about 9 of its fine cells apart.
    @Test func aWaveSomeCellsWideIsDrawn() async throws {
        for half in [10.0, 20, 33, 45] {
            let curve = try await ScriptedPlane.curve(across: -half...half, upward: -half * 0.8...half * 0.8) {
                sine($0) - sine($1)
            }
            #expect(curve.isWhole, "\(half)")
            for point in curve.runs.joined() {
                let (sum, difference) = (point.across + point.height, point.across - point.height)
                let turns = [difference / (2 * .pi), sum / (2 * .pi) - 0.5]
                #expect(turns.contains { abs($0 - $0.rounded()) < 0.01 }, "\(half): \(point)")
            }
            #expect(Double(curve.segments.count) > half * half / 2, "\(half)")
        }
        // The first takes most of a coarse pass's places, and the last more of a
        // fine one's than it has once each cell near it is looked in.
        let windows = [
            (PlaneCurve.Pass.coarse, -15.0...13.0, -27.0...25.0), (.fine, -31.08...4.455, -50.99...15.56),
            (.fine, -19.573...19.109, -36.766...38.695),
        ]
        for (pass, across, upward) in windows {
            let sines = try await ScriptedPlane.curve(across: across, upward: upward, pass) { sine($0) - sine($1) }
            let cosines = try await ScriptedPlane.curve(across: across, upward: upward, pass) {
                cosine($0) - cosine($1)
            }
            #expect(sines.isWhole && cosines.isWhole, "\(pass) \(across)")
            #expect(min(sines.segments.count, cosines.segments.count) > 1_000, "\(pass) \(across)")
        }
    }

    /// So the curve does not shiver as the window is dragged.
    @Test func aCurveKeepsItsPointsAsTheWindowPans() async throws {
        let function: ScriptedPlane.Function = { $0 * $0 + $1 * $1 - 4 }
        let still = try await ScriptedPlane.curve(across: -5...5, .coarse, function)
        let moved = try await ScriptedPlane.curve(across: -4.3...5.7, upward: -4.4...3.6, .coarse, function)
        #expect(Set(still.runs.joined()) == Set(moved.runs.joined()))
    }

    @Test func aFailureEndsItAndACancelledTaskAsksForNothing() async throws {
        let window = try #require(PlotWindow(across: -5...5, upward: -4...4))
        await #expect(throws: EngineError.failed(.cannotBeSampled)) {
            try await PlaneCurve.sampled(in: window, .fine) { _ throws(EngineError) in throw .failed(.cannotBeSampled) }
        }
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await PlaneCurve.sampled(in: window, .fine) { _ in [1] }
        }
        // It is cancelled as its second call is answered, and makes no third.
        let plane = ScriptedPlane { $0 * $0 + $1 * $1 - 4 }
        let sampling = Task {
            try await PlaneCurve.sampled(in: window, .fine) { places in
                let values = await plane.values(at: places)
                if await plane.calls.count == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return values
            }
        }
        await #expect(throws: EngineError.cancelled) { try await sampling.value }
        #expect(await plane.calls.count == 2)
    }
}
