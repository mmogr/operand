import Plotting
import SwiftUI
import Testing

@testable import Graph

/// A curve's path is cut to the view, so every point of it is finite and
/// near the view however tall the curve is beside a pole.
struct ProjectionTests {
    static let size = CGSize(width: 400, height: 200)

    static func window(_ across: ClosedRange<Double>, _ upward: ClosedRange<Double>) throws -> PlotWindow {
        try #require(PlotWindow(across: across, upward: upward))
    }

    @Test(arguments: [1.0, 1e-250, 1e250])
    func aPoleIsCutToTheView(scale: Double) async throws {
        let window = try Self.window(-10 * scale...10 * scale, -5...5)
        let curve = try await Curve.sampled(in: window) { points in points.map { $0 == 0 ? nil : scale / $0 * 1e40 } }
        for shown in [window, window.zoomed(across: 1e12, upward: 1e12, about: Curve.Point(across: scale, height: 0))] {
            let path = Projection(window: shown, size: Self.size).path(of: curve.runs)
            guard !path.isEmpty else { continue }
            let box = path.boundingRect
            #expect(CGRect(x: -21, y: -11, width: 442, height: 222).contains(box), "\(box)")
        }
    }

    @Test func aSteepLineCrossesTheViewWhereItWouldUncut() async throws {
        let window = try Self.window(-10...10, -5...5)
        let curve = try await Curve.sampled(in: window) { points in points.map { ($0 - 3) * 1e200 } }
        let box = Projection(window: window, size: Self.size).path(of: curve.runs).boundingRect
        #expect(abs(box.midX - 260) < 1 && box.width < 2 && box.height > 199)
    }

    @Test func aPlaceAndItsPointAreEachOthers() throws {
        let projection = Projection(window: try Self.window(-10...10, -5...5), size: Self.size)
        let place = projection.place(at: CGPoint(x: 100, y: 50))
        #expect(place == Curve.Point(across: -5, height: 2.5))
        #expect(projection.across(place.across) == 0.25 && projection.down(place.height) == 0.25)
    }
}
