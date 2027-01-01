import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI
import TestSupport
import Testing

@testable import Graph

/// A gesture moves the window at once, and the curve is sampled for the
/// newest window without the drawing waiting: windows passed are not
/// sampled, and no curve is drawn after a newer one.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphModelTests {
    static let size = CGSize(width: 400, height: 200)
    static let id = 7

    static func model(_ curves: [PlottedCurve] = [], by sampler: GatedSampler = GatedSampler()) -> GraphModel {
        let model = GraphModel { _, _ in
            { points throws(EngineError) in try await sampler.heights(at: points) }
        }
        model.resize(to: size)
        model.show(curves)
        return model
    }

    /// The curve of the line `line`, of a height that is `value`, or that is
    /// not known yet.
    static func curve(_ id: Int = id, line: String = "1", value: String? = "0", over: Name? = nil) -> PlottedCurve {
        PlottedCurve(
            id: id, style: CurveStyle(slot: 0), line: tree(line), height: value.map { .init(whole($0), over: over) })
    }

    private static func whole(_ digits: String) -> Structure {
        WholeNumber(digits: digits).map(Structure.whole) ?? .operation(.list, [])
    }

    private static func tree(_ digits: String) -> ExpressionTree {
        (try? ExpressionTree(writing: whole(digits), ids: IdentitySource())) ?? .empty
    }

    static func height(_ model: GraphModel, _ id: Int = id) -> Double? {
        model.drawn[id]?.curve.runs.first?.first?.height
    }

    /// Waits until the curve drawn is the sampling numbered `height`.
    static func isDrawn(_ height: Double, in model: GraphModel) async {
        while Self.height(model) != height { await Task.yield() }
    }

    static func isNear(_ one: ClosedRange<Double>, _ other: ClosedRange<Double>) -> Bool {
        abs(one.lowerBound - other.lowerBound) < 1e-9 && abs(one.upperBound - other.upperBound) < 1e-9
    }

    @Test func aDragMovesTheWindowWithTheFinger() {
        let model = Self.model()
        #expect(Self.isNear(model.window.across, -10...10) && Self.isNear(model.window.upward, -5...5))
        model.pan(by: CGSize(width: 40, height: 20))
        #expect(Self.isNear(model.window.across, -12...8) && Self.isNear(model.window.upward, -4...6))
    }

    /// The window is 20 across 400 points, and 10 up 200.
    @Test func aDragBeginsWithWhatTheFingerMovedPastTheFirstTenPoints() {
        for (moved, past) in [
            (CGSize(width: -6, height: 7), CGSize.zero), (CGSize(width: 12, height: 0), CGSize(width: 2, height: 0)),
            (CGSize(width: -110, height: 0), CGSize(width: -100, height: 0)),
            (CGSize(width: 30, height: -40), CGSize(width: 24, height: -32)),
        ] {
            let (begun, panned) = (Self.model(), Self.model())
            begun.beginPan(by: moved)
            panned.pan(by: past)
            let (now, due) = (begun.window, panned.window)
            #expect(Self.isNear(now.across, due.across) && Self.isNear(now.upward, due.upward), "\(moved)")
        }
    }

    @Test func aPinchZoomsAboutTheFingersAndADoubleTapShowsTheStartingWindow() {
        let model = Self.model()
        let start = model.window
        let fingers = CGPoint(x: 300, y: 50)
        let before = Projection(window: model.window, size: Self.size).place(at: fingers)
        for _ in 0..<20 { model.zoom(by: 1.1, about: fingers) }
        let after = Projection(window: model.window, size: Self.size).place(at: fingers)
        #expect(abs(before.across - after.across) < 1e-9 && abs(before.height - after.height) < 1e-9)
        #expect(model.window.across.upperBound - model.window.across.lowerBound < 3)
        model.restore()
        #expect(model.window == start)
    }

    @Test func noGestureMakesAWindowThatIsNotOne() {
        let model = Self.model()
        for factor in [0, -1, .nan, .infinity, 1e300, 1e-300] {
            model.zoom(by: factor, about: CGPoint(x: 10, y: 10))
            model.pan(by: CGSize(width: factor * 1e300, height: factor))
        }
        for _ in 0..<2_000 { model.zoom(by: 3) }
        for _ in 0..<4_000 { model.zoom(by: 0.3) }
        #expect(model.window.across.upperBound.isFinite && model.window.upward.lowerBound.isFinite)
        model.resize(to: .zero)
        model.restore()
        #expect(Self.isNear(model.window.across, -10...10))
    }

    @Test func aViewOfAnotherShapeKeepsTheMiddleAndTheUnitsAlike() {
        let model = Self.model()
        model.pan(by: CGSize(width: -100, height: 0))
        model.resize(to: CGSize(width: 300, height: 600))
        #expect(Self.isNear(model.window.across, -5...15) && Self.isNear(model.window.upward, -20...20))
    }

    @Test func duringALongDragASlowCurveIsStillDrawnAndTheWindowsPassedAreNotSampled() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        for _ in 0..<10 { model.pan(by: CGSize(width: -4, height: 0)) }
        #expect(Self.isNear(model.window.across, -8...12))
        #expect(await sampler.begun == [-10])
        // The first sampling ends in the middle of the drag, and is drawn.
        await sampler.open()
        await model.settle()
        let begun = await sampler.begun
        #expect(begun.contains(-8) || begun.contains { abs($0 + 8) < 1e-9 })
        #expect(begun.allSatisfy { abs($0 + 10) < 1e-9 || abs($0 + 8) < 1e-9 })
        #expect(await sampler.cancelled == 0)
        let across = model.drawn[Self.id]?.curve.runs.first?.first?.across ?? .nan
        #expect(abs(across + 8) < 1e-9)
    }

    @Test func aCurveIsDrawnFromASamplingWhoseWindowHasMovedOnUntilTheNextIsDone() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        model.pan(by: CGSize(width: -40, height: 0))
        await sampler.release()
        await Self.isDrawn(1, in: model)
        await sampler.hasBegun(2)
        #expect(Self.height(model) == 1)
        await sampler.release()
        await Self.isDrawn(2, in: model)
    }

    @Test func aSamplingWhoseWindowIsLeftBehindIsCancelledAndNeverDrawn() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        model.pan(by: CGSize(width: -4_000, height: 0))
        await sampler.hasBegun(2)
        // The newer one ends first, and the older after it.
        await sampler.open()
        await model.settle()
        while await sampler.cancelled == 0 { await Task.yield() }
        #expect(Self.height(model) == 2)
        #expect(await sampler.begun.count == 2)
    }

    @Test func aCurveWithAValueThatChangesEveryFrameIsDrawnAsItGoes() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        for value in 1...5 {
            // The value is worked out before the curve is known again.
            model.show([Self.curve(value: nil)])
            model.show([Self.curve(value: "\(value)")])
        }
        #expect(await sampler.begun.count == 1)
        await sampler.release()
        await Self.isDrawn(1, in: model)
        await sampler.open()
        await model.settle()
        #expect(Self.height(model) == 2)
        #expect(await sampler.begun.count == 2)
        model.show([Self.curve(value: nil)])
        #expect(Self.height(model) == 2)
    }

    @Test func aCurveWhoseLineIsEditedGoesAtOnceAndIsNeverDrawnAsItWas() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        await sampler.release()
        await Self.isDrawn(1, in: model)
        model.pan(by: CGSize(width: 40, height: 0))
        await sampler.hasBegun(2)
        model.show([Self.curve(line: "2", value: "0")])
        #expect(model.drawn.isEmpty)
        await sampler.hasBegun(3)
        await sampler.release()
        while await sampler.cancelled == 0 { await Task.yield() }
        #expect(model.drawn.isEmpty)
        await sampler.release()
        await Self.isDrawn(3, in: model)
        model.show([Self.curve(line: "3", value: nil)])
        #expect(model.drawn.isEmpty)
    }

    @Test func aCurveTakenAwayIsNotDrawnWhenItsSamplingEnds() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.curve()], by: sampler)
        await sampler.hasBegun(1)
        model.show([])
        await sampler.open()
        while await sampler.cancelled == 0 { await Task.yield() }
        #expect(model.drawn.isEmpty && model.curves.isEmpty)
    }

    /// A slider gives a curve another height at each value, and whoever takes in
    /// what the graph says is to be told only once it can say something else.
    @Test func whoeverFollowsWhatIsSaidIsToldOfNothingAsACurveNothingIsSaidOfChanges() async {
        let model = GraphModel { _, _ in { points throws(EngineError) in points } }
        model.resize(to: Self.size)
        model.show([Self.curve(value: "1", over: GraphModel.usualName)])
        await model.settle()
        nonisolated(unsafe) var told = 0
        withObservationTracking {
            _ = model.said
        } onChange: {
            told += 1
        }
        model.show([Self.curve(value: "2", over: GraphModel.usualName)])
        await model.settle()
        #expect(told == 0 && model.drawn.count == 1 && model.said.isEmpty)
    }

    @Test func aCurveThatCannotBeSampledIsNotDrawnAndSaysWhyUntilItCan() async {
        let model = GraphModel { height, _ in
            { points throws(EngineError) in
                if height.variable == nil { throw .failed(.cannotBeSampled) }
                return points
            }
        }
        model.resize(to: Self.size)
        let name = GraphModel.usualName
        model.show([Self.curve(over: name)])
        await model.settle()
        #expect(model.drawn.count == 1 && model.sentence(of: Self.id) == nil)
        model.show([Self.curve(value: "1")])
        await model.settle()
        #expect(model.drawn.isEmpty && model.sentence(of: Self.id) == "The engine cannot draw a curve of this.")
        #expect(model.said == [Self.id: "The engine cannot draw a curve of this."])
        #expect(GraphView.spoken(model) == "x from minus 10 to 10, y from minus 5 to 5. No curves.")
        model.show([Self.curve(value: "1", over: name)])
        await model.settle()
        #expect(model.drawn.count == 1 && model.sentence(of: Self.id) == nil && model.said.isEmpty)
    }

    @Test func theHorizontalAxisIsTheNamesTheCurvesAreOver() async throws {
        let model = GraphModel { _, _ in { points in points } }
        model.resize(to: Self.size)
        let time = try #require(Name("t"))
        let (across, over, level) = (
            Self.curve(1, over: GraphModel.usualName), Self.curve(2, over: time), Self.curve(3)
        )
        for (curves, name, spoken) in [
            ([across, level], nil, "x"), ([level], nil, "x"), ([over, level, over], "t", "t"),
            ([across, over], "x, t", "x and t"),
        ] {
            model.show(curves)
            await model.settle()
            #expect(GraphView.axisName(model) == name)
            #expect(GraphView.spoken(model).hasPrefix("\(spoken) from minus 10 to 10, y"))
        }
    }

    /// Through the engine's queue: the sampling of a line edited while the
    /// engine is on it does not stand in the way of the next, and a pan far
    /// away is sampled after the window it left.
    @Test func throughTheQueueTheNewestLineAndWindowAreDrawn() async throws {
        let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
        let model = GraphModel(EngineQueue(engine), clock: TestClock())
        model.resize(to: Self.size)
        let name = GraphModel.usualName
        model.show([Self.curve(line: "1", value: "1", over: name)])
        while await Self.requests(of: engine).isEmpty { await Task.yield() }
        model.show([Self.curve(line: "2", value: "2", over: name)])
        model.pan(by: CGSize(width: -4_000, height: 0))
        while model.drawn.isEmpty {
            for request in await Self.requests(of: engine) { await engine.release(request) }
            await Task.yield()
        }
        #expect(model.drawn[Self.id]?.curve.runs.first?.first?.across == 190)
        let asked = await Self.requests(of: engine)
        #expect(
            asked.first?.expression == Self.whole("1")
                && asked.dropFirst().allSatisfy { $0.expression == Self.whole("2") })
    }

    private static func requests(of engine: ScriptedEngine) async -> [HeightsRequest] {
        await engine.events.compactMap { if case .beganHeights(let request) = $0 { request } else { nil } }
    }
}
