import SwiftUI
import Testing

@testable import Graph

/// The lines a region has with Increase Contrast, which are thinner than any
/// curve, and stay on the graph as it is moved.
struct HatchTests {
    /// How far from the nearest line `place` is, in points: along its row, across.
    private static func distance(_ across: Double, _ height: Double, _ window: ClosedRange<Double>) throws -> Double {
        let size = CGSize(width: 400, height: 400)
        let projection = Projection(window: try ProjectionTests.window(window, window), size: size)
        let place = CGPoint(x: projection.across(across) * size.width, y: projection.down(height) * size.height)
        var (start, nearest) = (CGPoint.zero, Double.infinity)
        projection.hatching().forEach { element in
            switch element {
            case .move(let point): start = point
            case .line(let end):
                let along = (place.y - start.y) / (end.y - start.y)
                nearest = min(nearest, abs(start.x + (end.x - start.x) * along - place.x))
            default: break
            }
        }
        return nearest
    }

    @Test func theLinesStayWhereTheyAreOnTheGraphAsItIsMovedAndZoomed() throws {
        // The grid is 2 apart, so a line is half a unit from the next.
        #expect(try Self.distance(0, 0, -10...10) < 0.01 && Self.distance(1, 1.5, -10...10) < 0.01)
        #expect(try abs(Self.distance(0.25, 0, -10...10) - 5) < 0.01)
        for (low, high) in [(-9.3, 10.7), (-3.7, 16.3), (-17.1, 2.9), (-8.0, 8.0), (-7.7, 8.4)] {
            #expect(try Self.distance(0, 0, low...high) < 0.01 && Self.distance(1, 1.5, low...high) < 0.01, "\(low)")
            #expect(try Self.distance(0.25, 0, low...high) > 4, "\(low)")
        }
    }

    /// Between 9 and 23 points apart at any zoom, and all over the view.
    @Test func theLinesAreAsFarApartAtAnyZoom() throws {
        for zoom in stride(from: 1.0, to: 12, by: 0.3) {
            for place in [-9.9, -4.4, 0.3, 7.7, 9.9] {
                #expect(try Self.distance(place / zoom, 9.9 / zoom, (-10 / zoom)...(10 / zoom)) < 11.6, "\(zoom)")
            }
        }
    }
}
