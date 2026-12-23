import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI
import TestSupport
import Testing

@testable import Graph

/// A finger held on a curve moves a point along it. What is said of the point
/// is never the height of another, and stays until the graph changes.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct TracingTests {
    /// 40 points to each unit of x and of y, with 0 in the middle.
    static let size = CGSize(width: 800, height: 400)
    let tracer = GatedTracer()
    let clock = TestClock()

    static func curve(_ id: Int, value: String = "0") -> PlottedCurve {
        PlottedCurve(
            id: id, style: CurveStyle(slot: id), line: .empty,
            height: .init(.whole(WholeNumber(digits: value)!), over: Name("x")))
    }

    /// Curve 0 is y = x/2, and curve 1 is −2 left of 1 and 2 right of it, with
    /// no value from 5 to 6.
    func model() async -> GraphModel {
        let source: TraceReader.Source = { [tracer] question throws(EngineError) in
            try await tracer.height(at: question)
        }
        let model = GraphModel(tracer: source, clock: clock) { _, id in
            { points in points.map { id == 0 ? $0 / 2 : (5...6).contains($0) ? nil : $0 < 1 ? -2 : 2 } }
        }
        model.resize(to: Self.size)
        model.show([Self.curve(0), Self.curve(1)])
        await model.settle()
        return model
    }

    static func place(_ across: Double, _ height: Double) -> CGPoint {
        CGPoint(x: 400 + across * 40, y: 200 - height * 40)
    }

    static func words(_ model: GraphModel) -> [String?] {
        model.trace.map { [TraceWords($0).place, TraceWords($0).value] } ?? []
    }

    @Test func aFingerHeldNearACurveTracesItAndOneAwayFromAnyDoesNot() async throws {
        let model = await model()
        for point in [Self.place(4, 0), Self.place(-8, 4), Self.place(5.5, -2)] {
            #expect(model.curve(near: point) == nil)
            model.trace(from: point)
            #expect(model.trace == nil)
        }
        model.trace(from: Self.place(-6, -2.8))
        #expect(model.trace?.curve.id == 0)
        model.leaveTrace()
        // Between the two, but nearer the level one.
        model.trace(from: Self.place(-5, -2.2))
        #expect(model.trace?.curve.id == 1)
    }

    /// The nearest place on the curve is up and to the right of the finger,
    /// and the point keeps that far from it.
    @Test func thePointFollowsTheFingerAlongItsCurveAtRoundNumbers() async throws {
        let model = await model()
        model.trace(from: Self.place(2, 0.875))
        #expect(model.trace?.across.text == "1.95")
        let place = try #require(model.trace.flatMap(model.place))
        #expect(abs(place.x - Self.place(1.95, 0).x) < 1e-6 && abs(place.y - Self.place(0, 0.975).y) < 1e-6)
        model.trace(to: Self.place(-4, -1.9))
        #expect(model.trace?.curve.id == 0 && model.trace?.across.text == "−4.05")
        model.trace(to: CGPoint(x: -50, y: 900))
        #expect(model.trace?.across.text == "−10" && model.trace?.finger == CGPoint(x: 0, y: 400))
    }

    @Test func atAJumpThePointIsOnOneSideOrTheOtherAndInAGapThereIsNone() async throws {
        let model = await model()
        model.trace(from: Self.place(0, -2))
        for step in stride(from: 0.0, through: 2, by: 0.01) {
            model.trace(to: Self.place(step, -2))
            guard let trace = model.trace, let place = model.place(of: trace) else { continue }
            #expect(abs(place.y - Self.place(0, trace.across.value < 1 ? -2 : 2).y) < 0.01, "\(step)")
        }
        model.trace(to: Self.place(5.5, 0))
        let trace = try #require(model.trace)
        #expect(model.place(of: trace) == nil)
        await tracer.answer("0", with: .notKnown)
        await tracer.answer("5.5", with: .noValue)
        await model.reader.settle()
        #expect(Self.words(model) == ["x = 5.5", "No value here"])
    }

    @Test func aHeightIsSaidOnceItComesAndNeverThatOfAnotherNumber() async throws {
        let model = await model()
        model.trace(from: Self.place(2, 1))
        #expect(Self.words(model) == ["x = 2", nil])
        await tracer.hasAsked(1)
        for across in [2.5, 3, 3.5] { model.trace(to: Self.place(across, 1)) }
        await tracer.answer("2", with: try GatedTracer.value("111"))
        await tracer.hasAsked(2)
        #expect(Self.words(model) == ["x = 3.5", nil])
        await tracer.answer("3.5", with: try GatedTracer.value("175", isApproximate: true))
        await model.reader.settle()
        #expect(Self.words(model) == ["x = 3.5", "y ≈ 175"])
        // The numbers passed while the first was worked out are not asked.
        #expect(await tracer.asked == ["2", "3.5"])
        model.trace(to: Self.place(3.51, 1.5))
        #expect(Self.words(model) == ["x = 3.5", "y ≈ 175"])
        model.trace(to: Self.place(4, 2))
        #expect(Self.words(model) == ["x = 4", nil])
        await tracer.answer("4", with: .notKnown)
        await model.reader.settle()
        #expect(Self.words(model) == ["x = 4", "Height not worked out"])
    }

    /// The curve is of an answer that is approximate itself.
    @Test func noHeightOfAnApproximateCurveIsSaidToBeWhole() async throws {
        let model = await model()
        let height = PlottedCurve.Height(.whole(WholeNumber(digits: "0")!), over: Name("x"), isApproximate: true)
        model.show([PlottedCurve(id: 0, style: CurveStyle(slot: 0), line: .empty, height: height)])
        await model.settle()
        model.trace(from: Self.place(2, 1))
        await tracer.answer("2", with: try GatedTracer.value("1"))
        await model.reader.settle()
        #expect(Self.words(model) == ["x = 2", "y ≈ 1"])
    }

    @Test func aSlowHeightIsStoppedOnceTheFingerHasMovedOnAndNotBefore() async throws {
        let model = await model()
        model.trace(from: Self.place(2, 1))
        await tracer.hasAsked(1)
        model.trace(to: Self.place(3, 1.5))
        // One until the wait is said, and one until the first is stopped.
        await clock.waitUntilSleeping(2)
        await clock.move(by: .milliseconds(99))
        #expect(await tracer.asked == ["2"])
        await clock.move(by: .milliseconds(1))
        await tracer.hasStopped(1)
        await tracer.answer("3", with: try GatedTracer.value("3"))
        await model.reader.settle()
        #expect(await tracer.stopped == ["2"])
        #expect(Self.words(model) == ["x = 3", "y = 3"])
    }

    /// A trace of curve 0 that the finger has left.
    func left() async throws -> GraphModel {
        let model = await model()
        model.trace(from: Self.place(2, 1))
        await tracer.answer("2", with: try GatedTracer.value("1"))
        await model.reader.settle()
        model.leaveTrace()
        #expect(Self.words(model) == ["x = 2", "y = 1"])
        return model
    }

    enum Change: CaseIterable { case touch, pan, zoom, resize, value, deletion }

    static func make(_ change: Change, to model: GraphModel) {
        switch change {
        case .touch: model.touch()
        case .pan: model.pan(by: CGSize(width: 5, height: 0))
        case .zoom: model.zoom(by: 2)
        case .resize: model.resize(to: CGSize(width: 500, height: 400))
        case .value: model.show([curve(0, value: "9"), curve(1)])
        case .deletion: model.show([curve(1)])
        }
    }

    @Test(arguments: Change.allCases)
    func aTraceLeftStaysUntilTheGraphIsTouchedItsCurveChangesOrTheWindowMoves(change: Change) async throws {
        let model = try await left()
        model.show([Self.curve(1), Self.curve(0)])
        #expect(Self.words(model) == ["x = 2", "y = 1"])
        Self.make(change, to: model)
        #expect(model.trace == nil)
    }

    @Test func aSecondFingerDoesNotEndATraceAndAnEndedOneIsNotFollowed() async throws {
        let model = await model()
        model.trace(from: Self.place(2, 1))
        await tracer.hasAsked(1)
        model.touch()
        #expect(model.trace?.isHeld == true)
        model.pan(by: CGSize(width: 5, height: 0))
        await tracer.hasStopped(1)
        model.trace(to: Self.place(3, 1))
        #expect(model.trace == nil)
    }

    @Test func aCurveIsTracedAStepAtATimeFromTheMiddleToTheEdges() async throws {
        let model = await model()
        let curve = model.curves[0]
        #expect(model.stepped(curve, by: 0)?.finger == Self.place(0, 0))
        model.trace(curve, by: 1)
        await tracer.answer("0.5", with: try GatedTracer.value("4", isApproximate: true))
        await model.reader.settle()
        #expect(model.trace.map { TraceWords($0).spoken } == "x 0.5, y approximately 4")
        model.trace(curve, by: -2)
        #expect(model.trace?.across.text == "−0.5" && model.trace?.finger == Self.place(-0.5, -0.25))
        for _ in 0..<40 { model.trace(curve, by: -1) }
        #expect(model.trace?.across.text == "−10")
        // Another curve starts from the middle.
        model.trace(model.curves[1], by: 1)
        #expect(model.trace?.across.text == "0.5")
        await tracer.answer("−0.5", with: .notKnown)
    }
}
