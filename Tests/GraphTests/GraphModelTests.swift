import EngineInterface
import Plotting
import SwiftUI
import Testing

@testable import Graph

/// A gesture moves the window at once, and the curve is sampled for the
/// newest window without the drawing waiting: windows passed are not
/// sampled, and no curve is drawn after a newer one.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct GraphModelTests {
    static let size = CGSize(width: 400, height: 200)
    static let id = 7

    static func model(_ curves: [PlottedCurve] = []) -> GraphModel {
        let model = GraphModel()
        model.resize(to: size)
        model.show(curves)
        return model
    }

    static func gated(_ sampler: GatedSampler, id: Int = id, revision: Int = 0) -> PlottedCurve {
        PlottedCurve(id: id, revision: revision) { points throws(EngineError) in
            try await sampler.heights(at: points)
        }
    }

    static func height(_ model: GraphModel, _ id: Int = id) -> Double? {
        model.drawn[id]?.runs.first?.first?.height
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
        let model = Self.model([Self.gated(sampler)])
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
        let across = model.drawn[Self.id]?.runs.first?.first?.across ?? .nan
        #expect(abs(across + 8) < 1e-9)
    }

    @Test func aCurveIsDrawnFromASamplingWhoseWindowHasMovedOnUntilTheNextIsDone() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.gated(sampler)])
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
        let model = Self.model([Self.gated(sampler)])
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

    @Test func aCurveWhoseFunctionChangesEveryFrameIsDrawnAsItGoes() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.gated(sampler)])
        await sampler.hasBegun(1)
        for revision in 1...5 { model.show([Self.gated(sampler, revision: revision)]) }
        #expect(await sampler.begun.count == 1)
        await sampler.release()
        await Self.isDrawn(1, in: model)
        await sampler.open()
        await model.settle()
        #expect(Self.height(model) == 2)
        #expect(await sampler.begun.count == 2)
    }

    @Test func aCurveTakenAwayIsNotDrawnWhenItsSamplingEnds() async {
        let sampler = GatedSampler()
        let model = Self.model([Self.gated(sampler)])
        await sampler.hasBegun(1)
        model.show([])
        await sampler.open()
        while await sampler.cancelled == 0 { await Task.yield() }
        #expect(model.drawn.isEmpty && model.curves.isEmpty && model.style(of: Self.id) == nil)
    }

    @Test func aCurveKeepsItsStyleWhenAnotherIsTakenAwayAndTheNextTakesTheOneFree() {
        let curves = (0..<3).map { number in
            PlottedCurve(id: number, revision: 0) { $0.map { _ in 0 } }
        }
        let model = Self.model(Array(curves[0...1]))
        #expect(model.style(of: curves[1].id)?.slot == 1)
        model.show([curves[1]])
        #expect(model.style(of: curves[1].id)?.slot == 1)
        model.show([curves[1], curves[2]])
        #expect(model.style(of: curves[2].id)?.slot == 0)
    }

    @Test func aCurveThatCannotBeSampledIsNotDrawnAndIsNotAskedForAgain() async {
        let sampler = GatedSampler()
        await sampler.open()
        let model = Self.model([Self.gated(sampler)])
        await model.settle()
        #expect(model.drawn.count == 1)
        model.show([PlottedCurve(id: Self.id, revision: 1) { _ throws(EngineError) in throw .failed(.couldNotDoThis) }])
        await model.settle()
        #expect(model.drawn.isEmpty)
        #expect(GraphView.spoken(model) == "x from minus 10 to 10, y from minus 5 to 5. No curves.")
    }
}
