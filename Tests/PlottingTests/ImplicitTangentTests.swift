import Testing

@testable import Plotting

/// The curve of an equation with a tangent in it: many branches, each between
/// two poles.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct ImplicitTangentTests {
    @Test func noSegmentCrossesAnAsymptoteOfATangent() async throws {
        let asymptotes = (-5...5).map { (Double($0) + 0.5) * Double.pi }
        for (across, upward) in [(-10.0...10.0, -5.0...5.0), (-3...14, -20...20), (-6...6, -1...1)] {
            for pass in [PlaneCurve.Pass.coarse, .fine] {
                let upright = try await ScriptedPlane.curve(across: across, upward: upward, pass) { across, height in
                    tangent(across).map { height - $0 }
                }
                let level = try await ScriptedPlane.curve(across: upward, upward: across, pass) { across, height in
                    tangent(height).map { across - $0 }
                }
                for line in asymptotes {
                    #expect(!upright.crosses(line) { $0.across } && !level.crosses(line) { $0.height })
                }
                let inside = asymptotes.count { across.contains($0) }
                #expect(upright.runs.count > inside - 1 && level.runs.count > inside - 1)
            }
        }
    }

    /// Everywhere tan(xy) = 1 is drawn, xy is near π/4 and whole turns of π
    /// from it, and no nearer a pole.
    @Test func noSegmentCrossesACurvedPole() async throws {
        let curve = try await ScriptedPlane.curve { across, height in tangent(across * height).map { $0 - 1 } }
        #expect(curve.segments.count > 500)
        for (start, end) in curve.segments {
            for part in stride(from: 0, through: 1, by: 0.125) {
                let across = start.across + (end.across - start.across) * part
                let turns = across * (start.height + (end.height - start.height) * part) / .pi - 0.25
                #expect(abs(turns - turns.rounded()) < 0.05)
            }
        }
    }

    /// A curve goes on beside its pole until it is within a cell of it, or the
    /// window ends. The last two windows have cells four times as high as wide,
    /// and four times as wide as high.
    @Test func eachBranchOfATangentGoesOnUntilItIsWithinACellOfItsPole() async throws {
        for (across, upward) in [
            (-10.0...10.0, -8.0...8.0), (-10...10, -5...5), (-3...14, -20...20), (-6...6, -1...1),
            (-7...8, -28.5...31.5), (-11.7...12.3, -2.9...3.1),
        ] {
            let window = "\(across) \(upward)"
            let grid = PlaneGrid(window: try #require(PlotWindow(across: across, upward: upward)))
            let cell = grid.across[1] - grid.across[0]
            let upright = try await ScriptedPlane.curve(across: across, upward: upward) { across, height in
                tangent(across).map { height - $0 }
            }
            let level = try await ScriptedPlane.curve(across: upward, upward: across) { across, height in
                tangent(height).map { across - $0 }
            }
            let turned = level.runs.map { run in run.map { Curve.Point(across: $0.height, height: $0.across) } }
            #expect(upright.isWhole && level.isWhole, "\(window)")
            let inside = (-6...6).count { across.contains((Double($0) + 0.5) * .pi) }
            for runs in [upright.runs, turned] {
                #expect(runs.count > inside - 1, "\(window)")
                for end in runs.flatMap({ [$0[0], $0[$0.count - 1]] })
                where across.contains(end.across) && upward.contains(end.height) {
                    let turns = end.across / .pi - 0.5
                    #expect(abs(turns - turns.rounded()) * .pi < cell, "\(window): \(end)")
                }
            }
        }
    }

    /// A call may wait for a line's result, so one is not to go to each cell a
    /// branch goes through. The searches after the cells are divided take about 30.
    @Test func manyBranchesAreFollowedInFewCalls() async throws {
        let window = try #require(PlotWindow(across: -20...20, upward: -16...16))
        let upright = ScriptedPlane { across, height in tangent(across).map { height - $0 } }
        let level = ScriptedPlane { across, height in tangent(height).map { across - $0 } }
        for plane in [upright, level] {
            let curve = try await PlaneCurve.sampled(in: window, .fine, fills: true) { await plane.values(at: $0) }
            let calls = await plane.calls.count
            #expect(curve.isWhole && calls <= 45, "\(calls)")
            #expect(curve.runs.count >= 11)
        }
    }

    /// Far from its roots a branch is a line beside its pole, with less than a
    /// cell between the two. The first window has one that the places first
    /// looked at leave no trace of. In the third 15 are followed. In the fourth
    /// one is found only by looking where nothing is seen, while the rest are
    /// still followed. In the fifth more is found so than there are places for,
    /// and in the last there are, as the largest cells are divided first.
    @Test func aTangentIsDrawnAwayFromItsRootsAndInAWideWindow() async throws {
        for (across, upward, unseen) in [
            (1.377...9.769, 6.674...21.218, 1), (-6.324...8.968, 3.96...24.53, 0),
            (-22.277...24.451, -13.72...14.57, 0), (-5.4584807749...5.0945709685, 4.6674005740...14.1088726933, 0),
            (-4.0707547113...48.7036810193, -21.2643449689...6.7245482832, 0),
            (-23.2711029039...37.5386130746, 2.6223233051...8.8864281386, 1),
        ] {
            for pass in [PlaneCurve.Pass.coarse, .fine] {
                let window = "\(across) \(upward) \(pass)"
                let upright = try await ScriptedPlane.curve(across: across, upward: upward, pass) { across, height in
                    tangent(across).map { height - $0 }
                }
                let level = try await ScriptedPlane.curve(across: upward, upward: across, pass) { across, height in
                    tangent(height).map { across - $0 }
                }
                let poles = (-8...16).map { (Double($0) + 0.5) * Double.pi }.filter(across.contains)
                #expect(upright.isWhole && level.isWhole, "\(window)")
                for pole in poles {
                    #expect(!upright.crosses(pole) { $0.across } && !level.crosses(pole) { $0.height }, "\(window)")
                }
                guard pass == .fine else { continue }
                #expect(min(upright.runs.count, level.runs.count) >= poles.count - unseen, "\(window)")
            }
        }
    }

    /// Between a branch and its pole is less than a cell here, and a coarse pass
    /// would show at most one of the three. A fine one shows each.
    @Test func aCoarsePassGivesNothingWhereItWouldLackMostOfTheCurve() async throws {
        let high = try await ScriptedPlane.curve(across: -3.72...6.61, upward: 12.4...18.9, .coarse) { across, height in
            tangent(across).map { height - $0 }
        }
        let curved = try await ScriptedPlane.curve(across: -6.4...2.6, upward: -1.7...15.8, .coarse) { across, height in
            tangent(across * height).map { $0 - 1 }
        }
        #expect(high == PlaneCurve(runs: [], region: [], isWhole: false) && curved == high)
        let still = try await ScriptedPlane.curve(across: -3.72...6.61, upward: 12.4...18.9) { across, height in
            tangent(across).map { height - $0 }
        }
        #expect(still.isWhole && still.runs.count == 3)
    }

    /// A division that finds more than there are places for is made again of the
    /// cells the curve is seen in alone, and so each branch still gets to the
    /// window's edge or about a cell, which is 0.25 here, from its pole.
    @Test func branchesAreFollowedWhereWhatIsUnseenIsTooMuch() async throws {
        let (across, upward) = (-4.070754711307718...48.70368101934994, -21.264344968932036...6.72454828317584)
        let curve = try await ScriptedPlane.curve(across: across, upward: upward) { across, height in
            tangent(across).map { height - $0 }
        }
        #expect(curve.isWhole)
        for end in curve.runs.flatMap({ [$0[0], $0[$0.count - 1]] }) where across.contains(end.across) {
            let turns = end.across / .pi - 0.5
            #expect(!upward.contains(end.height) || abs(turns - turns.rounded()) * .pi < 0.3, "\(end)")
        }
    }

    /// Of 32 branches about a coarse cell wide a coarse pass shows some. A fine
    /// one shows each, about where it crosses the middle of the window, and has
    /// not the places to follow them all to its edges.
    @Test func moreBranchesThanThereArePlacesForEndShort() async throws {
        for pass in [PlaneCurve.Pass.coarse, .fine] {
            let curve = try await ScriptedPlane.curve(across: -10...10, upward: -8...8, pass) {
                $1 - sine(5 * $0) / cosine(5 * $0)
            }
            #expect(curve.isWhole && !curve.runs.isEmpty)
            for turn in -16..<16 {
                let pole = (Double(turn) + 0.5) * .pi / 5
                #expect(!curve.crosses(pole) { $0.across }, "\(pass) \(pole)")
                guard pass == .fine, abs(pole + .pi / 10) < 9.9 else { continue }
                #expect(curve.runs.contains { $0.contains { abs($0.across - pole - .pi / 10) < 0.05 } }, "\(pole)")
            }
        }
    }
}
