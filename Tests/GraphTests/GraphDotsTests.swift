import EngineInterface
import ExpressionCore
import Observation
import Plotting
import SwiftUI
import TestSupport
import Testing

@testable import Graph

/// The dots of made-up points, on the curves `TracingTests` draws, at 40
/// points to each unit of x and of y.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphDotsTests {
    private static func point(
        _ across: Double, _ height: Double, _ kinds: Set<CurvePoint.Kind> = [.root], on curves: [Int] = [0]
    ) -> GraphPoint {
        let tenths = Int((across * 10).rounded())
        let digits = WholeNumber(digits: String(tenths.magnitude), isNegative: tenths < 0)!
        return MadePoints.made(
            kinds, across: EngineResult(.init(.decimal(digits, scale: 1)), check: .symbolic), height: nil,
            at: .init(across: across, height: height), on: curves)
    }

    private static func model(_ points: [GraphPoint]) async -> GraphModel {
        let model = await TracingTests().model()
        model.take { $0 = [[0]: points] }
        return model
    }

    @Test func aDotThatWouldRunIntoAnotherIsLeftOutUnlessItIsSelected() async throws {
        let (first, near, far) = (Self.point(0, 0), Self.point(0.4, 0), Self.point(0.5, 0))
        let model = await Self.model([first, near, far])
        #expect(model.dots.map(\.id) == [first.id, far.id])
        model.select(near.id)
        #expect(model.dots.map(\.id) == [near.id])
        // Five times as near, there is room for all.
        model.zoom(by: 5)
        #expect(Set(model.dots.map(\.id)) == Set([first.id, near.id, far.id]))
    }

    /// The points come a curve, or two that meet, at a time.
    @Test func dotsOfDifferentCurvesDoNotRunIntoEachOther() async throws {
        let ones = [Self.point(0, 0), Self.point(2, 0)]
        let twos = [Self.point(0.2, 0, on: [1]), Self.point(1, 0, on: [1])]
        let met = Self.point(2.1, 0, [.intersection], on: [0, 1])
        let model = await Self.model([])
        model.take { $0 = [[0]: ones, [1]: twos, [0, 1]: [met]] }
        #expect(model.dots.map(\.id) == [ones[0].id, twos[1].id, ones[1].id])
    }

    /// A view asks for them before the graph has a size, which is not observed.
    @Test func aViewThatAskedForTheDotsTooSoonIsToldOfThem() async throws {
        let model = GraphModel { _, _ in { $0.map { _ in nil } } }
        await confirmation { told in
            withObservationTracking {
                #expect(model.dots.isEmpty)
            } onChange: {
                told()
            }
            model.take { $0 = [[0]: [Self.point(0, 0)]] }
        }
    }

    /// One comes into the window beside another, and neither goes.
    @Test func aDragLeavesTheDotsAsTheyAre() async throws {
        let model = await Self.model([Self.point(-10.2, 0), Self.point(-9.9, 0), Self.point(3, 1.5)])
        let dots = model.dots
        #expect(dots.count == 2)
        model.pan(by: CGSize(width: 100, height: 0))
        #expect(model.dots == dots)
    }

    @Test func aTapWithin22PointsOfADotSelectsItAndOneElsewhereSelectsNone() async throws {
        let (root, other) = (Self.point(0, 0), Self.point(1, 0.5))
        let model = await Self.model([root, other])
        model.tap(at: CGPoint(x: 400, y: 221))
        #expect(model.selected == root)
        model.tap(at: CGPoint(x: 425, y: 190))
        #expect(model.selected == other)
        model.tap(at: CGPoint(x: 400, y: 223))
        #expect(model.selected == nil)
    }

    @Test func aTraceBroughtToADotOfItsCurveSelectsItAndPastItGoesOn() async throws {
        // One of the other curve, at −4, is passed.
        let model = await Self.model([Self.point(-4, -2, on: [1]), Self.point(0, 0)])
        model.trace(from: TracingTests.place(-4.1, -2))
        #expect(model.trace?.curve.id == 1 && model.selected?.place.across == -4)
        model.leaveTrace()
        #expect(model.trace == nil && model.selected != nil)
        model.trace(from: TracingTests.place(-3, -1.5))
        #expect(model.trace?.curve.id == 0 && model.selected == nil)
        model.trace(to: TracingTests.place(-4, -2))
        #expect(model.trace != nil && model.selected == nil)
        model.trace(to: TracingTests.place(-0.1, 0))
        #expect(model.selected?.place.across == 0 && model.trace?.height == nil)
        model.trace(to: TracingTests.place(2, 0))
        #expect(model.selected == nil && model.trace?.across.text == "2")
        model.trace(to: TracingTests.place(0, 0))
        model.leaveTrace()
        #expect(model.trace == nil && model.selected?.place.across == 0)
    }

    /// sin x across the closed phone, where a root or a turn is every 30 points.
    @Test func alongSinXMostNumbersAreReadAndEachDotIsStillStoppedAt() async throws {
        let size = CGSize(width: 382, height: 384)
        let tracer = GatedTracer()
        let source: TraceReader.Source = { question throws(EngineError) in try await tracer.height(at: question) }
        let model = GraphModel(tracer: source, clock: TestClock()) { _, _ in { $0.map { sin($0) } } }
        model.resize(to: size)
        model.show([TracingTests.curve(0)])
        await model.settle()
        let quarters = (-6...6).map { Double($0) * .pi / 2 }
        model.take { $0 = [[0]: quarters.map { Self.point($0, sin($0)) }] }
        let unit = size.width / 20
        let finger = { (across: Double) in
            CGPoint(x: size.width / 2 + across * unit, y: size.height / 2 - sin(across) * unit)
        }
        model.trace(from: finger(-9.9))
        var (read, stops) = (0, Set<GraphPoint.ID>())
        for tenth in -99...99 {
            model.trace(to: finger(Double(tenth) / 10))
            if let dot = model.selected { stops.insert(dot.id) } else { read += 1 }
        }
        #expect(stops.count == quarters.count)
        #expect(read > 199 / 2)
        // A finger seen on one side of a dot and then the other goes over it.
        model.trace(to: finger(-0.5))
        model.trace(to: finger(0.5))
        #expect(model.selected == nil && model.trace?.across.text == "0.5")
    }

    /// The point is still, and its height is asked for though it was before.
    @Test(arguments: [true, false])
    func aTraceWhoseDotGoesIsAskedAboutWhereItIs(isLifted: Bool) async throws {
        let test = TracingTests()
        let model = await test.model()
        model.trace(from: TracingTests.place(2, 1))
        await test.tracer.hasAsked(1)
        model.take { $0 = [[0]: [Self.point(2, 1)]] }
        model.trace(to: TracingTests.place(2, 1))
        #expect(model.selected != nil)
        // The next question is about the same number, and must not be taken for it.
        await test.tracer.hasStopped(1)
        model.take { $0 = [:] }
        if isLifted { model.leaveTrace() }
        await test.tracer.answer("2", with: try GatedTracer.value("1"))
        await model.reader.settle()
        #expect(TracingTests.words(model) == ["x = 2", "y = 1"])
    }

    /// Where two curves meet goes when the other of them changes.
    @Test func aTraceOnAMeetingIsAskedAboutWhenTheOtherCurveChanges() async throws {
        let test = TracingTests()
        let model = await test.model()
        model.take { $0 = [[0, 1]: [Self.point(4, 2, [.intersection], on: [0, 1])]] }
        model.trace(from: TracingTests.place(4, 2))
        let curve = try #require(model.trace?.curve.id)
        #expect(model.selected != nil)
        model.show([TracingTests.curve(curve), TracingTests.curve(1 - curve, value: "9")])
        #expect(model.selected == nil)
        await test.tracer.answer("4", with: try GatedTracer.value("2"))
        await model.reader.settle()
        #expect(TracingTests.words(model) == ["x = 4", "y = 2"])
    }

    @Test func aTraceMovedAStepAtATimeLeavesTheSelectedPoint() async throws {
        let model = await Self.model([Self.point(0, 0)])
        model.select(model.points[0].id)
        model.trace(TracingTests.curve(0), by: 1)
        #expect(model.selected == nil && model.trace != nil)
        model.select(model.points[0].id)
        #expect(model.trace == nil)
    }

    @Test func whatADotIsIsToldWithoutItsColour() {
        #expect(PointDot([.root]).shape == .disc && PointDot([.root, .minimum]).shape == .disc)
        #expect(PointDot([.maximum]).shape == .ring && PointDot([.minimum]).shape == .ring)
        #expect(PointDot([.intersection]).shape == .square)
    }

    @Test func voiceOverReadsWhatADotIsAndWhereAlongTheAxis() {
        #expect(
            DotElements.spoken(MarkedPlace.places(of: [MadePoints.root()])[0]) == "Root, x approximately 1.414213562")
        #expect(DotElements.spoken(MarkedPlace.places(of: [MadePoints.minimum])[0]) == "Minimum, x 0")
    }

    /// The one selected is kept first, and the rest around it.
    @Test func voiceOverReadsTheDotsFromLeftToRightWhicheverIsSelected() async throws {
        let model = await Self.model([Self.point(-4, 0), Self.point(1, 0), Self.point(6, 0)])
        for point in model.points {
            model.select(point.id)
            #expect(DotElements.across(model.spots).map(\.point) == model.points)
        }
    }

    /// A ring's middle is the ground, a disc's its curve's colour.
    @Test func dotsAreDrawnInTheWindow() async throws {
        let model = GraphSnapshotTests.model()
        await model.settle()
        let points = [
            Self.point(-5, 6, on: [1]), Self.point(5, -5, [.minimum], on: [1]),
            Self.point(5, 6, [.intersection], on: [1, 2]), Self.point(40, 0, on: [1]),
        ]
        model.take { $0 = [[1]: points] }
        let pixels = try GraphSnapshotTests.pixels(model)
        let place = { GraphSnapshotTests.point(model, $0, $1) }
        #expect(pixels.isAmber(near: place(-5, 6)))
        let ring = place(5, -5)
        #expect(!pixels.isAmber(near: ring) && pixels.isAmber(near: CGPoint(x: ring.x + 4.5, y: ring.y)))
        #expect(pixels.isGrey(near: place(5, 6)) && !pixels.isAmber(near: place(5, 6)))
    }
}
