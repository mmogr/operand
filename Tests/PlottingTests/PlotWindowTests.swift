import Testing

@testable import Plotting

struct PlotWindowTests {
    private let window = PlotWindow(across: -10...10, upward: -5...5)

    @Test func aPanMovesBothSpans() throws {
        let window = try #require(window)
        #expect(window.panned(across: 2, upward: -1) == PlotWindow(across: -8...12, upward: -6...4))
    }

    @Test func aZoomKeepsItsPointWhereItIs() throws {
        let window = try #require(window)
        #expect(
            window.zoomed(across: 2, upward: 2, about: Curve.Point(across: 0, height: 0))
                == PlotWindow(across: -5...5, upward: -2.5...2.5))
        #expect(
            window.zoomed(across: 2, upward: 1, about: Curve.Point(across: 10, height: 0))
                == PlotWindow(across: 0...10, upward: -5...5))
        #expect(
            window.zoomed(across: 0.5, upward: 0.5, about: Curve.Point(across: 10, height: 5))
                == PlotWindow(across: -30...10, upward: -15...5))
    }

    @Test func aWindowNoCurveCanBeSampledInDoesNotExist() {
        #expect(PlotWindow(across: 0...0, upward: 0...1) == nil)
        #expect(PlotWindow(across: 0...1, upward: 1...1) == nil)
        #expect(PlotWindow(across: 1...1.000_000_000_001, upward: 0...1) == nil)
        #expect(PlotWindow(across: -.infinity...0, upward: 0...1) == nil)
        #expect(PlotWindow(across: -1e308...1e308, upward: 0...1) == nil)
        #expect(PlotWindow(across: 0...1e-300, upward: 0...1) == nil)
    }

    @Test func aPanOrAZoomPastTheBoundsGivesTheSameWindow() throws {
        let window = try #require(window)
        #expect(window.panned(across: 1e300, upward: 0) == window)
        #expect(window.panned(across: .nan, upward: 0) == window)
        #expect(window.zoomed(across: 0, upward: 1, about: Curve.Point(across: 0, height: 0)) == window)
        #expect(window.zoomed(across: .infinity, upward: 1, about: Curve.Point(across: 0, height: 0)) == window)
        var near = window
        for _ in 0..<2_000 { near = near.zoomed(across: 2, upward: 2, about: Curve.Point(across: 1, height: 1)) }
        #expect(
            near.across.lowerBound < near.across.upperBound && near.across.upperBound - near.across.lowerBound < 1e-9)
        var far = window
        for _ in 0..<2_000 { far = far.zoomed(across: 0.5, upward: 0.5, about: Curve.Point(across: 1, height: 1)) }
        #expect(far.across.upperBound.isFinite && far.across.upperBound > 1e270)
    }
}
