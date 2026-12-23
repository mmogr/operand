import Testing

@testable import Plotting

/// Where a curve's samples say a point to mark may be.
struct MarkedPlacesTests {
    private static func places(
        across: ClosedRange<Double> = -10...10, upward: ClosedRange<Double> = -5...5,
        _ function: @escaping @Sendable (Double) -> Double?
    ) async throws -> [Range<Double>] {
        let window = try #require(PlotWindow(across: across, upward: upward))
        return try await ScriptedSampler.curve(across: across, upward: upward, function).places(in: window)
    }

    /// Each point has one place, and the places are few and narrow.
    @Test func eachRootAndTurningPointHasAPlaceAndOneAlone() async throws {
        let cases: [(function: @Sendable (Double) -> Double?, points: [Double])] = [
            ({ $0 * $0 - 2 }, [-2.0.squareRoot(), 0, 2.0.squareRoot()]), ({ abs($0) }, [0]),
            ({ $0 * $0 * $0 / 9 }, [0]), ({ ($0 - 0.3) * ($0 - 0.3) }, [0.3]),
            ({ $0 < 0 ? nil : $0.squareRoot() }, [0]),
            ({ $0 < 0.123 ? nil : ($0 - 0.123).squareRoot() }, [0.123]),
            ({ abs($0) > 2 ? nil : (4 - $0 * $0).squareRoot() }, [-2, 0, 2]),
            ({ $0 == 0 ? nil : 1 / $0 + 0.5 }, [-2]), ({ $0 - 10 }, [10]), ({ $0 + 10 }, [-10]),
            (
                { min($0 * $0 - 1, 3 - $0 * $0) },
                [-3.0.squareRoot(), -2.0.squareRoot(), -1, 0, 1, 2.0.squareRoot(), 3.0.squareRoot()]
            ),
        ]
        for (index, item) in cases.enumerated() {
            let places = try await Self.places(item.function)
            for point in item.points {
                #expect(places.count(where: { $0.contains(point) }) == 1, "\(index), \(point): \(places)")
            }
            #expect(places.count <= item.points.count + 4, "\(index)")
            #expect(places.allSatisfy { $0.upperBound - $0.lowerBound < 0.5 }, "\(index)")
        }
    }

    @Test func thePlacesAreInOrderInTheWindowAndNoneOverlap() async throws {
        let functions: [@Sendable (Double) -> Double?] = [
            { sine($0) }, { $0 == 0 ? nil : sine(1 / $0) }, { $0 == 0 ? nil : 1 / $0 },
            { $0 < 0 ? nil : $0.squareRoot() },
            { sine($0) / cosine($0) }, { $0.truncatingRemainder(dividingBy: 1) },
            { sine($0 * 200) < 0 ? nil : 1 },
        ]
        for across in [-10.0...10, 0.001...0.3, -1e9...1e6, 1e-9...2e-9] {
            for function in functions {
                let places = try await Self.places(across: across, function)
                #expect(places.count <= Curve.maximumPlaces)
                #expect(places.allSatisfy { !$0.isEmpty })
                #expect(zip(places, places.dropFirst()).allSatisfy { $0.upperBound <= $1.lowerBound })
                if let first = places.first, let last = places.last {
                    #expect(first.lowerBound >= across.lowerBound && last.upperBound <= across.upperBound.nextUp)
                }
            }
        }
    }

    @Test func aLevelStretchHasNoPlaceButItsEnds() async throws {
        for level in [0.5, -2] { #expect(try await Self.places { _ in level }.count == 2) }
        #expect(try await Self.places { _ in 20 }.isEmpty)
    }

    @Test func aPointFarAboveOrBelowTheWindowHasNoPlace() async throws {
        #expect(try await Self.places { 40 + $0 * $0 }.isEmpty)
        #expect(try await Self.places { -40 - $0 * $0 }.isEmpty)
        #expect(try await Self.places(upward: -5...50) { 40 + $0 * $0 }.count(where: { $0.contains(0) }) == 1)
    }

    @Test func aFastWaveIsLookedInNearTheMiddleAlone() async throws {
        let places = try await Self.places(across: 0...20) { sine($0 * 60) }
        #expect(places.count == Curve.maximumPlaces)
        #expect(places.contains { $0.contains(10) })
        #expect(!places.contains { $0.contains(0.1) || $0.contains(19.9) })
    }
}
