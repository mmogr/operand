import Testing

@testable import Plotting

/// The curve of an equation in x and y where it crosses itself, or nearly does.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct ImplicitCrossingTests {
    @Test func whereACurveCrossesItselfItIsDrawnThrough() async throws {
        // Two lines cross at 0: something is drawn within a fine cell of it on
        // each of the four sides.
        let crossed = try await ScriptedPlane.curve { $0 * $0 - $1 * $1 }
        for (right, above) in [(1.0, 1.0), (1, -1), (-1, 1), (-1, -1)] {
            #expect(
                crossed.runs.joined().contains {
                    $0.across * right > 0 && $0.height * above > 0 && abs($0.across) < 10.0 / 128
                })
        }
        for (start, end) in crossed.segments {
            #expect(abs(abs(start.across) - abs(start.height)) < 1e-3)
            #expect(abs(abs((start.across + end.across) / 2) - abs((start.height + end.height) / 2)) < 0.03)
        }
    }

    /// So close in, the values about a crossing are a few of the last places of
    /// numbers near 1, and change by whole ones of those.
    @Test func whereTwoCurvesCrossIsDrawnUntilDoublesNoLongerTellThem() async throws {
        let crossings: [(middle: Double, function: ScriptedPlane.Function)] = [
            (.pi / 2, { sine($0) - sine($1) }), (0, { cosine($0) - cosine($1) }),
        ]
        for (index, (middle, function)) in crossings.enumerated() {
            for half in [1e-3, 1e-5, 2.5e-6, 1e-6, 5e-7] {
                for pass in [PlaneCurve.Pass.coarse, .fine] {
                    let name = "\(index) \(half) \(pass)"
                    let span = middle - half...middle + half
                    let curve = try await ScriptedPlane.curve(across: span, upward: span, pass, function)
                    #expect(curve.isWhole, "\(name)")
                    let cell = 2 * half / (pass == .coarse ? 32 : 128)
                    let places = curve.runs.joined().map { ($0.across - middle, $0.height - middle) }
                    // Each arm of the cross has a point in each two cells of it.
                    for (right, above) in [(1.0, 1.0), (1, -1), (-1, 1), (-1, -1)] {
                        for part in stride(from: 0.1, to: 1, by: 0.1) {
                            let isDrawn = places.contains {
                                abs($0.0 - right * part * half) < cell * 2 && abs($0.1 - above * part * half) < cell * 2
                            }
                            #expect(isDrawn, "\(name) \(right) \(above) \(part)")
                        }
                    }
                    #expect(curve.runs.count < 8, "\(name)")
                }
            }
        }
    }

    /// In this window it all but touches a cell's side at (−10.93, 4.19), and
    /// crosses it twice there.
    @Test func aCurveThatAllButTouchesACellsSideHasNoGapThere() async throws {
        let (across, upward) = (-12.150261398794607...12.824656705854133, -15.373015861874446...15.715100852143035)
        let curve = try await ScriptedPlane.curve(across: across, upward: upward) { sine($0) + cosine($1) - 0.5 }
        #expect(curve.isWhole && curve.runs.count > 10)
        for run in curve.runs where run.first != run.last {
            for end in [run[0], run[run.count - 1]] {
                #expect(!across.contains(end.across) || !upward.contains(end.height), "\(end)")
            }
        }
    }

    /// x² − y² = c has a branch each side of an axis, and which axis is told by
    /// c's sign alone.
    @Test func twoBranchesThatNearlyMeetAreJoinedTheRightWay() async throws {
        for level in [1e-3, 1e-4, 1e-5] {
            let beside = try await ScriptedPlane.curve { $0 * $0 - $1 * $1 - level }
            #expect(beside.runs.count == 2 && !beside.crosses(0) { $0.across }, "\(level)")
            let above = try await ScriptedPlane.curve { $0 * $0 - $1 * $1 + level }
            #expect(above.runs.count == 2 && !above.crosses(0) { $0.height }, "\(level)")
            // The four arms of xy = c leave one cell by its four sides. With c
            // less than this the branches are a tenth of a cell apart, and are
            // drawn as if they crossed.
            for sign in [1.0, -1] where level > 5e-5 {
                let bent = try await ScriptedPlane.curve { $0 * $1 - sign * level }
                #expect(bent.runs.count == 2 && !bent.crosses(0) { $0.across }, "\(sign) \(level)")
            }
        }
    }
}
