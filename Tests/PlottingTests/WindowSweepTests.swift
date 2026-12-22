import Testing

@testable import Plotting

/// Breaks and steep pieces over many places in windows of many shapes: what
/// is found must not depend on where a pole falls among the samples, or on
/// how tall the window is.
struct WindowSweepTests {
    private static let widths = [1.0, 2, 5, 10, 20, 50, 64, 80, 100]
    private static let heights = [2.0, 5, 10, 32, 50]

    /// `count` places across `half` either side of 0, evenly spread and at no
    /// even step.
    private static func places(_ count: Int, within half: Double) -> [Double] {
        (1...count).map { index in
            let turn = Double(index) * 0.618_033_988_749_895
            return (turn - turn.rounded(.down) - 0.5) * 1.96 * half
        }
    }

    @Test(arguments: [1, 2]) func aPoleBreaksAt40PlacesInEachOf45Windows(power: Int) async throws {
        for half in Self.widths {
            for height in Self.heights {
                for pole in Self.places(40, within: half) {
                    let curve = try await ScriptedSampler.curve(across: -half...half, upward: -height...height) {
                        power == 1 ? 1 / ($0 - pole) : 1 / (($0 - pole) * ($0 - pole))
                    }
                    let name = "1/(x - \(pole))^\(power) over ±\(half), ±\(height)"
                    #expect(curve.runs.count == 2, "\(name)")
                    let (before, after) = (try #require(curve.runs.first?.last), try #require(curve.runs.last?.first))
                    #expect(before.across < pole && pole < after.across, "\(name)")
                }
            }
        }
    }

    /// At ±100 by ±50 the samples nearest a pole may both be in the window.
    @Test func aPoleBreaksAtAThousandPlacesInAWideTallWindow() async throws {
        for pole in Self.places(1_000, within: 100) {
            for curve in [
                try await ScriptedSampler.curve(across: -100...100, upward: -50...50) { 1 / ($0 - pole) },
                try await ScriptedSampler.curve(across: -100...100, upward: -50...50) {
                    1 / (($0 - pole) * ($0 - pole))
                },
            ] { #expect(curve.runs.count == 2, "a pole at \(pole)") }
        }
    }

    @Test func aTangentBreaksAtEachAsymptoteIn45WindowShapes() async throws {
        for half in Self.widths {
            for height in Self.heights {
                for shift in Self.places(4, within: 1.6) {
                    let span = shift - half...shift + half
                    let curve = try await ScriptedSampler.curve(across: span, upward: -height...height) {
                        sine($0) / cosine($0)
                    }
                    let poles = (-50...50).map { (Double($0) + 0.5) * .pi }.filter(span.contains)
                    #expect(curve.runs.count == poles.count + 1, "tan over \(span), ±\(height)")
                }
            }
        }
    }

    @Test func aSteepPieceThatCrossesZeroIsJoinedIn45WindowShapes() async throws {
        for half in Self.widths {
            for height in Self.heights {
                for place in Self.places(8, within: half) {
                    let curves = [
                        try await ScriptedSampler.curve(across: -half...half, upward: -height...height) {
                            arctangent(1_000 * ($0 - place))
                        },
                        try await ScriptedSampler.curve(across: -half...half, upward: -height...height) {
                            cubeRoot($0 - place)
                        },
                    ]
                    for curve in curves { #expect(curve.runs.count == 1, "at \(place) over ±\(half), ±\(height)") }
                }
            }
        }
    }

    /// The search closes in on the pole of ln|x - 1/3| to where it has no
    /// value, and both sides still go down off the screen.
    @Test func aLogarithmsPoleRunsOffTheScreenOnBothSides() async throws {
        let curve = try await ScriptedSampler.curve { $0 == 1.0 / 3 ? nil : logarithm(abs($0 - 1.0 / 3)) }
        #expect(curve.runs.count == 2)
        #expect(try #require(curve.runs.first?.last?.height) < -10)
        #expect(try #require(curve.runs.last?.first?.height) < -10)
    }

    private func cubeRoot(_ value: Double) -> Double {
        value == 0 ? 0 : (value < 0 ? -1 : 1) * exponential(logarithm(abs(value)) / 3)
    }
}
