import EngineInterface
import Plotting
import SwiftUI
import Testing

@testable import Graph

/// The window a graph opens on has 0 in its middle, unless higher or lower it holds
/// more of the points near the middle that are marked.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct StartingWindowTests {
    /// The graph of a closed phone over four sliders: 8.4 units of y.
    static let low = CGSize(width: 376, height: 158)

    /// The graph of `heights` in a view of the size `size`.
    static func model(
        in size: CGSize = low, _ heights: [@Sendable (Double) -> Double?]
    ) async -> GraphModel {
        let model = GraphModel { _, id in { points in points.map { heights[id]($0) } } }
        model.resize(to: size)
        model.show(curves(heights.count))
        await model.settle()
        return model
    }

    private static func curves(_ count: Int, line: String = "1") -> [PlottedCurve] {
        (0..<count).map { GraphModelTests.curve($0, line: line, value: "\($0)", over: GraphModel.usualName) }
    }

    private static func middle(_ model: GraphModel) -> Double {
        (model.window.upward.lowerBound + model.window.upward.upperBound) / 2
    }

    @Test func itHoldsTheTurningPointsOfASineLiftedOffTheAxisAndTheAxis() async {
        let model = await Self.model([{ sin(2 * $0 + 1) + 3 }])
        #expect(model.window.upward.lowerBound < -0.8 && model.window.upward.upperBound > 4.6)
        #expect(GraphModelTests.isNear(model.window.across, -10...10))
        // A higher graph holds them with 0 in the middle.
        let high = await Self.model(in: CGSize(width: 376, height: 280), [{ sin(2 * $0 + 1) + 3 }])
        #expect(Self.middle(high) == 0)
    }

    /// The graph of a closed phone on its side over sliders is under three units high:
    /// it shows more both ways, by as little as holds them, and no more than twice.
    @Test func aLowGraphShowsMoreWhereThatHoldsThemAll() async {
        let model = await Self.model(in: CGSize(width: 545, height: 75), [{ sin(2 * $0 + 1) + 3 }])
        #expect(GraphModelTests.isNear(model.window.across, -20...20))
        #expect(model.window.upward.lowerBound < 1.7 && model.window.upward.upperBound > 4.3)
        let (across, upward) = (model.window.across, model.window.upward)
        #expect(
            abs((upward.upperBound - upward.lowerBound) / 75 - (across.upperBound - across.lowerBound) / 545) < 1e-9)
        // The vertex and the roots of one, and too high a curve for that.
        let roots = await Self.model([{ $0 * $0 - 9 }])
        #expect(roots.window.across.upperBound > 10 && roots.window.upward.lowerBound < -9.4)
        let high = await Self.model([{ $0 * $0 * $0 - 12 * $0 }])
        #expect(GraphModelTests.isNear(high.window.across, -10...10) && Self.middle(high) == 0)
    }

    /// A phone that opens gives the graph its width and then its height; a slider's
    /// row that gets taller takes a little of that.
    @Test func itIsFoundAgainForAnotherSizeAndNotForOneALittleLower() async {
        let sine: @Sendable (Double) -> Double? = { sin(2 * $0 + 1) + 3 }
        let model = await Self.model(in: CGSize(width: 376, height: 280), [sine])
        #expect(Self.middle(model) == 0)
        let opened = CGSize(width: 640, height: 95)
        for size in [CGSize(width: 640, height: 280), opened] {
            model.resize(to: size)
            await model.settle()
        }
        let fresh = await Self.model(in: opened, [sine])
        // But for a quarter, as the samples it is found from are not the same.
        #expect(model.window.across == fresh.window.across && abs(Self.middle(model) - Self.middle(fresh)) <= 0.25)
        #expect(model.window.upward.lowerBound < 1.8 && model.window.upward.upperBound > 4.2)
        let middle = Self.middle(model)
        model.resize(to: CGSize(width: 640, height: 80))
        #expect(abs(Self.middle(model) - middle) < 1e-9)
    }

    /// What is marked there: a root and a vertex, none, one far above the axis, more
    /// on the axis than off it, and none in what is only cut by a pole.
    @Test func itIsAboutTheAxisUnlessMorePointsAreElsewhere() async {
        let curves: [(Double, @Sendable (Double) -> Double?)] = [
            (0, { $0 * $0 - 1 }), (0, { exp($0) }), (19.5, { $0 * $0 + 20 }), (-20.5, { -20 - $0 * $0 }),
            (0, { 10 * cos($0) }), (0, { $0 == 0 ? nil : 1 / $0 }), (0, { tan($0) }), (0, { _ in 30 }),
            // Its turning points are past the middle half.
            (0, { 30 * cos(($0 + 8) / 10) }),
        ]
        for (index, (middle, height)) in curves.enumerated() {
            let found = await Self.middle(Self.model([height]))
            #expect(found == middle, "\(index)")
        }
    }

    @Test func itHoldsWhereTwoCurvesMeet() async {
        let model = await Self.model([{ $0 + 6 }, { 6 - $0 }, { 8 - $0 * 3 }])
        #expect(model.window.upward.lowerBound < 5.2 && model.window.upward.upperBound > 7.3)
    }

    /// The curve is never drawn in a window it then leaves: the window is found in the
    /// turn its samples come in, and stays as a slider lifts the curve out of it.
    @Test func theWindowIsFoundBeforeTheCurveIsDrawnAndStaysAsTheCurveMoves() async {
        let lone = GraphModel { height, _ in
            { points in points.map { $0 * $0 + (height.expression == .name(GraphModel.usualName) ? 60 : 20) } }
        }
        lone.resize(to: Self.low)
        lone.show(Self.curves(1))
        while lone.drawn.isEmpty { await Task.yield() }
        #expect(Self.middle(lone) == 19.5)
        await lone.settle()
        let window = lone.window
        let line = lone.curves[0]
        let height = PlottedCurve.Height(.name(GraphModel.usualName), over: GraphModel.usualName)
        lone.show([PlottedCurve(id: 0, style: line.style, line: line.line, height: height)])
        await lone.settle()
        #expect(lone.window == window)
        // A double tap finds it for the curve as it is.
        lone.restore()
        #expect(Self.middle(lone) == 59.5)
    }

    @Test func aDoubleTapShowsItAgainFromFarAwayAndANewCurveInAGraphWithNoneHasItsOwn() async {
        let heights: [@Sendable (Double) -> Double?] = [{ $0 * $0 + 20 }]
        let model = await Self.model(heights)
        let start = model.window
        for move in [
            { model.pan(by: CGSize(width: 9_000, height: 40)) }, { model.zoom(by: 30) }, { model.zoom(by: 0.01) },
        ] {
            move()
            await model.settle()
            model.restore()
            await model.settle()
            #expect(model.window == start)
        }
        model.show([])
        model.show(Self.curves(1, line: "2"))
        await model.settle()
        #expect(Self.middle(model) == 19.5)
        // One moved by hand is left where it is.
        model.pan(by: CGSize(width: 0, height: -900))
        let left = model.window
        model.show([])
        model.show(Self.curves(1, line: "3"))
        await model.settle()
        #expect(model.window == left)
    }
}
