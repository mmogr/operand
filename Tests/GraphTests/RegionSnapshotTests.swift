import ExpressionCore
import Plotting
import SwiftUI
import Testing

@testable import Graph

/// The disc of radius 4 as an equation draws it and as each inequality does,
/// read back inside it, outside it and round its edge.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct RegionSnapshotTests {
    private static func model(_ comparison: Comparison?, isOutside: Bool = false) async -> GraphModel {
        let model = GraphModel(
            plane: { _, _ in
                { places in
                    places.map {
                        let value = $0.across * $0.across + $0.height * $0.height - 16
                        return isOutside ? -value : value
                    }
                }
            },
            sampler: { _, _ in { $0.map { _ in nil } } })
        model.resize(to: GraphSnapshotTests.size)
        let plane = PlottedCurve.Plane(.name(GraphModel.usualName), comparison: comparison)
        // The second style, whose own dash an edge does not take.
        model.show([PlottedCurve(id: 1, style: CurveStyle(slot: 1), line: .empty, height: nil, plane: plane)])
        await model.settle()
        return model
    }

    /// How many of 200 places round the edge have the curve's own colour.
    private static func inked(_ model: GraphModel, _ pixels: Pixels) -> Int {
        (0..<200).count { step in
            let turn = Double(step) / 200 * 2 * .pi
            let place = GraphSnapshotTests.point(model, 4 * cos(turn), 4 * sin(turn))
            return pixels.hasBlue(in: CGRect(x: place.x - 0.5, y: place.y - 0.5, width: 1, height: 1))
        }
    }

    @Test(arguments: [Comparison.less, .lessOrEqual, .greater, .greaterOrEqual])
    func aRegionIsShadedOnItsSideAndItsEdgeIsDashedIfItIsNotInIt(comparison: Comparison) async throws {
        let isOutside = comparison == .greater || comparison == .greaterOrEqual
        let model = await Self.model(comparison, isOutside: isOutside)
        let pixels = try GraphSnapshotTests.pixels(model)
        for (across, height) in [(1.3, 1.3), (-2.4, 0.8), (6.3, 3.4), (-8.7, -5.2)] {
            let place = GraphSnapshotTests.point(model, across, height)
            let isIn = (hypot(across, height) < 4) != isOutside
            #expect(pixels.isShaded(at: place) == isIn, "\(across), \(height)")
        }
        // The axes' numbers are over the edge in a few of them.
        let inked = Self.inked(model, pixels)
        let isStrict = comparison == .less || comparison == .greater
        #expect(isStrict ? (90..<170).contains(inked) : inked > 190, "\(inked)")
        #expect(GraphView.spoken(model).hasSuffix("1 region."))
    }

    @Test func anEquationIsItsCurveWithNothingShadedAndItsStylesDash() async throws {
        let model = await Self.model(nil)
        let pixels = try GraphSnapshotTests.pixels(model)
        for (across, height) in [(1.3, 1.3), (6.3, 3.4)] {
            #expect(!pixels.isShaded(at: GraphSnapshotTests.point(model, across, height)))
        }
        #expect((90..<170).contains(Self.inked(model, pixels)))
    }

    /// Zoomed far into it a region is the whole view, and outside it none.
    @Test func aRegionFarWiderThanTheViewFillsItAndNoPointOfItsPathIsFarFromTheView() throws {
        let window = try #require(PlotWindow(across: 1...2, upward: 1...2))
        let projection = Projection(window: window, size: CGSize(width: 100, height: 100))
        func outline(_ low: Double, _ high: Double) -> [Curve.Point] {
            [(low, low), (high, low), (high, high), (low, high)].map { Curve.Point(across: $0.0, height: $0.1) }
        }
        let whole = projection.path(filling: [outline(-1e200, 1e200)])
        #expect(whole.contains(CGPoint(x: 1, y: 1)) && whole.contains(CGPoint(x: 99, y: 99)))
        #expect(CGRect(x: -6, y: -6, width: 112, height: 112).contains(whole.boundingRect))
        #expect(projection.path(filling: [outline(5, 9)]).isEmpty)
        let part = projection.path(filling: [outline(1.5, 9)])
        #expect(part.contains(CGPoint(x: 75, y: 25)) && !part.contains(CGPoint(x: 25, y: 75)))
    }

    /// The mark's edge is the region's, and VoiceOver says which.
    @Test func anInequalitysMarkIsASquareOfItsRegionWithItsEdge() {
        func image(_ comparison: Comparison?) -> CFData? {
            ImageRenderer(content: CurveMark(CurveStyle(slot: 1), isDrawn: true, comparison: comparison))
                .cgImage?.dataProvider?.data
        }
        let (strict, loose) = (image(.less), image(.lessOrEqual))
        #expect(strict != nil && strict == image(.greater) && loose == image(.greaterOrEqual))
        #expect(strict != loose && image(nil) != loose && image(nil) != strict)
        func spoken(_ comparison: Comparison?, _ isDrawn: Bool = true) -> String {
            CurveMark(CurveStyle(slot: 1), isDrawn: isDrawn, comparison: comparison).spoken
        }
        #expect(spoken(.less) == "Region, blue, with a dashed edge")
        #expect(spoken(.greaterOrEqual, false) == "Region not drawn, blue, with a solid edge")
        #expect(spoken(nil) == "Curve, \(CurveStyle(slot: 1).spoken)")
    }
}
