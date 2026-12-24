import Testing

@testable import Plotting

/// The curve of an equation in x and y: where the difference of its sides is
/// 0, and not where it only changes sign.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct ImplicitSamplingTests {
    @Test func aCircleIsOneClosedRunOfPointsOnIt() async throws {
        for pass in [PlaneCurve.Pass.coarse, .fine] {
            let curve = try await ScriptedPlane.curve(pass) { $0 * $0 + $1 * $1 - 4 }
            #expect(curve.isWhole && curve.runs.count == 1 && curve.region.isEmpty)
            let run = try #require(curve.runs.first)
            #expect(run.first == run.last && Set(run).count == run.count - 1)
            for point in run {
                #expect(abs((point.across * point.across + point.height * point.height).squareRoot() - 2) < 1e-3)
            }
            // The chords leave the circle by less than a point of a window 400
            // points wide in a fine pass.
            let furthest = curve.segments.map { start, end in
                let (across, height) = ((start.across + end.across) / 2, (start.height + end.height) / 2)
                return 2 - (across * across + height * height).squareRoot()
            }.max()
            #expect(try #require(furthest) < (pass == .fine ? 0.0025 : 0.025))
        }
    }

    /// 1/(x − p) in each of these windows, with p near the middle and near an
    /// edge, on a round number and off one.
    @Test func noSegmentCrossesAPoleOfAReciprocal() async throws {
        for width in [0.5, 3, 10, 400] {
            for part in [-0.8, -0.5, 0, 0.001, 0.37, 0.75] {
                let pole = part * width
                for pass in [PlaneCurve.Pass.coarse, .fine] {
                    let window = (across: -width...width, upward: -8.0...8.0)
                    let curve = try await ScriptedPlane.curve(across: window.across, upward: window.upward, pass) {
                        $0 == pole ? nil : $1 - width / ($0 - pole)
                    }
                    #expect(!curve.crosses(pole) { $0.across }, "\(width) \(part)")
                    // Both branches are there, each in one piece.
                    #expect(curve.isWhole && curve.runs.count == 2, "\(width) \(part) \(pass)")
                }
            }
        }
    }

    @Test func noSegmentCrossesAPoleWrittenAsAQuotientOrAProduct() async throws {
        // x/y = 1 has no point at y = 0, where the line y = x passes.
        let quotient = try await ScriptedPlane.curve { $1 == 0 ? nil : $0 / $1 - 1 }
        #expect(quotient.runs.count == 2 && !quotient.crosses(0) { $0.height })
        for point in quotient.runs.joined() { #expect(abs(point.across - point.height) < 1e-3) }
        // xy = 1 is y = 1/x.
        let product = try await ScriptedPlane.curve { $0 * $1 - 1 }
        #expect(product.runs.count == 2 && !product.crosses(0) { $0.across })
        // 1/x² has a pole and no change of sign there.
        let even = try await ScriptedPlane.curve { $0 == 0 ? nil : $1 - 1 / ($0 * $0) }
        #expect(even.runs.count == 2 && !even.crosses(0) { $0.across })
        // (y − x)/(y + x) = 0 is y = x alone: not y = −x, its pole.
        let ratio = try await ScriptedPlane.curve { $0 == -$1 ? nil : ($1 - $0) / ($1 + $0) }
        for point in ratio.runs.joined() { #expect(abs(point.across - point.height) < 1e-3) }
        #expect(ratio.runs.count == 2)
    }

    /// Beside a pole the two sides of a curve can be nearer than a cell, and
    /// then nothing its samples show need tell of the pole. c/(x − p), its size,
    /// c/(x − p)² and c/(x − p)⁴ pass over p only where their sides are nearer
    /// than half a cell, a cell further out.
    @Test func aPoleIsPassedOverOnlyWhereACurvesSidesAreNearerThanHalfACell() async throws {
        let shapes: [(root: Int, below: @Sendable (Double) -> Double)] = [
            (1, { $0 }), (1, { abs($0) }), (2, { $0 * $0 }), (4, { $0 * $0 * $0 * $0 }),
        ]
        var apart = 0
        for (shape, step, part) in shapes.flatMap({ shape in
            (0..<8).flatMap { step in (0..<4).map { (shape, step, $0) } }
        }) {
            let scale = 1e-6 * exponential(Double(step) * 1.9)
            let pole = -1.0 + Double(part) * 0.437
            for (pass, cell) in [(PlaneCurve.Pass.coarse, 0.25), (.fine, 0.0625)] {
                func gap(at height: Double) -> Double {
                    let half = scale / height
                    let once = shape.root == 1 ? half : half.squareRoot()
                    return 2 * (shape.root == 4 ? once.squareRoot() : once) / cell
                }
                let curve = try await ScriptedPlane.curve(pass) {
                    $0 == pole ? nil : $1 - scale / shape.below($0 - pole)
                }
                #expect(curve.isWhole && !curve.runs.isEmpty)
                if gap(at: cell) > 0.5 { apart += 1 }
                for (start, end) in curve.segments where (start.across < pole) != (end.across < pole) {
                    let height = max(abs(start.height), abs(end.height)) + cell
                    #expect(gap(at: height) < 0.5, "\(shape.root) \(scale) \(pole) \(pass)")
                }
            }
        }
        #expect(apart > 100)
    }

    /// What is between the two ends of a cell's side, from 0 to 1.
    @Test func aSideIsToldForARootAPoleAJumpOrTheEndOfADomain() {
        func turns(_ function: (Double) -> Double?) -> [PlaneSide.Turn]? {
            let (start, end) = (Curve.Point(across: 0, height: 0), Curve.Point(across: 1, height: 0))
            guard var side = PlaneSide(from: start, function(0), to: end, function(1)) else { return nil }
            var rounds = 0
            while case let places = side.next(), !places.isEmpty {
                side.take(places.map { function($0.across) })
                rounds += 1
            }
            #expect(rounds <= PlaneSide.maximumRounds)
            return side.turns.map(\.turn)
        }
        let third = 1.0 / 3
        #expect(turns { $0 - third } == [.root] && turns { arctangent(1000 * ($0 - third)) } == [.root])
        #expect(turns { ($0 - third) * ($0 - third) * ($0 - third) } == [.root])
        #expect(turns { $0 == third ? nil : 1 / ($0 - third) } == [.pole])
        #expect(turns { $0 < third ? -1 : 1 } == [.edge] && turns { $0 < third ? $0 - 1 : $0 } == [.edge])
        // Below 0 it ends with the domain; above it does not begin; and one that
        // changes sign first does both.
        #expect(turns { $0 < third ? -1 : nil } == [.edge] && turns { $0 < third ? 1 : nil }?.isEmpty == true)
        #expect(turns { $0 < 0.5 ? 0.2 - $0 : nil } == [.root, .edge])
        #expect(turns { $0 > 0.5 ? 0.8 - $0 : nil } == [.root] && turns { $0 + 1 } == nil)
        // A pole anywhere along the side, on a slope or not, and one of
        // a tangent.
        for pole in stride(from: 0.013, to: 1, by: 0.061) {
            for (scale, slope) in [(1.0, 0.0), (1e-3, 0), (1e9, 0), (1, 5), (1e-3, 0.5)] {
                let found = turns { $0 == pole ? nil : scale / ($0 - pole) + slope * ($0 - pole) }
                #expect(found == [.pole], "\(pole) \(scale) \(slope)")
            }
            #expect(turns { tangent($0 - pole + .pi / 2) } == [.pole], "\(pole)")
        }
        // The curve all but touches this side, and crosses it twice: there is
        // next to nothing at both ends, and more between.
        for (from, height) in [(-11.118033988749895, 16.763932022500212)] {
            let found = turns { sine(from + $0 / 4) + cosine(height) - 0.5 }
            #expect(found == [.root], "\(from) \(height)")
        }
    }

    /// The widest and the narrowest windows there are, and those furthest out.
    @Test func aWindowOfAnySizeAnywhereIsLookedAtOnALatticeOfItsOwnSize() async throws {
        let windows = [(0.0, 4.9e279), (0, 1e-280), (1, 1.3e-10), (-1e12, 130), (1e279, 1e279), (3e200, 1e192)]
        for (middle, half) in windows {
            let span = middle - half...middle + half
            let window = try #require(PlotWindow(across: span, upward: span), "\(middle) \(half)")
            let grid = PlaneGrid(window: window)
            #expect(zip(grid.across, grid.across.dropFirst()).allSatisfy { $0 < $1 } && grid.across.count <= 65 * 4 + 1)
            #expect(grid.across[0] <= span.lowerBound && grid.across[grid.across.count - 1] >= span.upperBound)
            for pass in [PlaneCurve.Pass.coarse, .fine] {
                // The line y = x moved by a tenth of the window, and a disc.
                let line = try await PlaneCurve.sampled(in: window, pass) { places in
                    places.map { $0.height - $0.across - half * 0.2 }
                }
                #expect(line.isWhole && line.runs.count == 1, "\(middle) \(half)")
                let disc = try await PlaneCurve.sampled(in: window, pass, fills: true) { places in
                    places.map { place in
                        let (across, height) = ((place.across - middle) / half, (place.height - middle) / half)
                        return across * across + height * height - 0.5
                    }
                }
                #expect(disc.isWhole && disc.runs.count == 1 && disc.region.count == 1, "\(middle) \(half)")
            }
        }
    }

    @Test func aJumpOverZeroIsNoCurve() async throws {
        let sign: @Sendable (Double) -> Double? = { $0 == 0 ? nil : $0 < 0 ? -1 : 1 }
        // |x|/x = 0 is nowhere, on a slope or not.
        for slope in [0, 0.5, -3] {
            let none = try await ScriptedPlane.curve { across, height in
                sign(across).map { $0 + slope * across * 0.1 + 0 * height }
            }
            #expect(none.runs.isEmpty == (slope >= 0) && none.isWhole)
        }
        let steps = try await ScriptedPlane.curve { across, height in sign(across).map { $0 - height } }
        #expect(steps.runs.count == 2 && !steps.crosses(0) { $0.across })
        let floors = try await ScriptedPlane.curve { $1 - $0.rounded(.down) }
        #expect(floors.runs.count == 9)
        for (start, end) in floors.segments { #expect(start.across.rounded(.down) == end.across.rounded(.down)) }
    }

    @Test func aSteepButContinuousCurveIsOneRun() async throws {
        let functions: [ScriptedPlane.Function] = [
            { $1 - arctangent(1000 * $0) }, { $1 - exponential(20 * $0) }, { $0 - arctangent(1000 * $1) },
            { $0 * $0 * $0 - $1 }, { 1e9 * ($1 - $0) }, { 1e-9 * ($1 - $0) },
        ]
        for function in functions {
            let curve = try await ScriptedPlane.curve(.fine, function)
            #expect(curve.runs.count == 1 && curve.isWhole)
        }
    }

    /// The first places are half apart here, and the circle is 0.04 across.
    @Test func aLoopSmallerThanACellIsFoundWhereTheExpressionComesNearZero() async throws {
        let circle: ScriptedPlane.Function = { across, height in
            (across - 0.33) * (across - 0.33) + (height - 0.21) * (height - 0.21) - 0.0004
        }
        // A coarse pass is whole without it.
        let coarse = try await ScriptedPlane.curve(across: -10...10, upward: -5...5, .coarse, circle)
        #expect(coarse == PlaneCurve(runs: [], region: [], isWhole: true))
        let curve = try await ScriptedPlane.curve(across: -10...10, upward: -5...5, .fine, circle)
        #expect(curve.isWhole && !curve.runs.isEmpty)
        for point in curve.runs.joined() {
            #expect(abs(point.across - 0.33) < 0.021 && abs(point.height - 0.21) < 0.021)
        }
    }

    @Test func aCurveEndsWithinACellOfWhereItsDomainDoes() async throws {
        let root = try await ScriptedPlane.curve { $0 < 0 || $1 < 0 ? nil : $0.squareRoot() + $1.squareRoot() - 1.5 }
        #expect(root.runs.count == 1)
        for coordinate in [\Curve.Point.across, \.height] {
            let least = try #require(root.runs.joined().map { $0[keyPath: coordinate] }.min())
            #expect(least >= 0 && least < 10.0 / 128)
        }
        let log = try await ScriptedPlane.curve { $0 <= 0 ? nil : $1 - logarithm($0) }
        #expect(log.runs.count == 1 && log.runs.joined().allSatisfy { $0.across > 0 })
        let nowhere = try await ScriptedPlane.curve { _, _ in nil }
        #expect(nowhere == PlaneCurve(runs: [], region: [], isWhole: true))
    }

    /// What its samples do not show is not drawn, and nothing says so.
    @Test func aCurveWithNoChangeOfSignIsNotSeen() async throws {
        let curve = try await ScriptedPlane.curve { ($0 - $1) * ($0 - $1) }
        #expect(curve == PlaneCurve(runs: [], region: [], isWhole: true))
    }
}
