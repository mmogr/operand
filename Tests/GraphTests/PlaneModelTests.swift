import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI
import Testing

@testable import Graph

/// An equation or an inequality in x and y is looked at coarsely as the window
/// moves, and closely once it rests, and what was drawn stays until there is a
/// newer drawing.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct PlaneModelTests {
    static let id = 3

    /// The value of a line at each place, held until the test lets it go.
    actor Gate {
        private(set) var begun: [Int] = []
        private var isOpen = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func pass(_ count: Int) async throws(EngineError) {
            begun.append(count)
            if !isOpen { await withCheckedContinuation { waiting.append($0) } }
            guard !Task.isCancelled else { throw .cancelled }
        }

        func open() {
            isOpen = true
            while !waiting.isEmpty { waiting.removeFirst().resume() }
        }

        /// Ends the call that has waited longest.
        func release() {
            if !waiting.isEmpty { waiting.removeFirst().resume() }
        }

        func shut() { isOpen = false }

        func hasBegun(_ count: Int) async {
            while begun.count < count { await Task.yield() }
        }
    }

    /// x² + y² − `radius`², the radius being the number of the plane's own
    /// expression.
    nonisolated static func value(_ plane: PlottedCurve.Plane, _ place: Curve.Point) -> Double {
        guard case .whole(let number) = plane.expression, let radius = Double(number.digits) else { return 1 }
        return place.across * place.across + place.height * place.height - radius * radius
    }

    static func model(_ gate: Gate) -> GraphModel {
        let model = GraphModel(
            plane: { plane, _ in
                { places throws(EngineError) in
                    try await gate.pass(places.count)
                    return places.map { Self.value(plane, $0) }
                }
            },
            sampler: { _, _ in { $0.map { _ in 0 } } })
        model.resize(to: CGSize(width: 400, height: 200))
        return model
    }

    static func curve(_ radius: Int = 3, _ comparison: Comparison? = nil, id: Int = id) throws -> PlottedCurve {
        let expression = Structure.whole(try #require(WholeNumber(digits: "\(radius)")))
        return PlottedCurve(
            id: id, style: CurveStyle(slot: 0), line: .empty, height: nil,
            plane: .init(expression, comparison: comparison))
    }

    /// The furthest any place drawn is from the origin.
    static func radius(_ model: GraphModel) -> Double? {
        model.planes.drawn[id]?.curve.runs.joined().map { hypot($0.across, $0.height) }.max()
    }

    private static func points(_ model: GraphModel) -> Int {
        model.planes.drawn[id]?.curve.runs.joined().count ?? 0
    }

    /// Lets the coarse pass end a call at a time, so the fine one is held at
    /// one of its first.
    private static func isDrawnCoarsely(_ model: GraphModel, by gate: Gate) async {
        while points(model) == 0 {
            await gate.release()
            await Task.yield()
        }
    }

    @Test func aCoarsePassIsDrawnAndThenAFineOne() async throws {
        let gate = Gate()
        let model = Self.model(gate)
        model.show([try Self.curve()])
        await gate.hasBegun(1)
        #expect(Self.points(model) == 0 && model.sentence(of: Self.id) == nil)
        await Self.isDrawnCoarsely(model, by: gate)
        let coarse = Self.points(model)
        await gate.open()
        await model.settle()
        #expect(Self.points(model) > coarse * 2)
        #expect(abs((Self.radius(model) ?? 0) - 3) < 1e-6)
        // Nothing is left to ask for.
        let asked = await gate.begun.count
        model.pan(by: .zero)
        await model.settle()
        #expect(await gate.begun.count == asked)
        #expect(GraphView.spoken(model) == "x from minus 10 to 10, y from minus 5 to 5. 1 curve.")
    }

    @Test func theDrawingStaysWhileTheWindowMovesAndNoWindowPassedIsLookedAt() async throws {
        let gate = Gate()
        let model = Self.model(gate)
        model.show([try Self.curve()])
        await gate.open()
        await model.settle()
        let drawn = model.planes.drawn[Self.id]?.curve
        await gate.shut()
        let before = await gate.begun.count
        for _ in 0..<20 { model.pan(by: CGSize(width: 0, height: 3)) }
        await gate.hasBegun(before + 1)
        for _ in 0..<20 { await Task.yield() }
        // The first window's coarse pass is the only one that runs.
        #expect(await gate.begun.count == before + 1)
        #expect(model.planes.drawn[Self.id]?.curve == drawn && drawn != nil)
        await gate.open()
        await model.settle()
        #expect(model.planes.drawn[Self.id]?.curve != drawn)
    }

    @Test func aFinePassIsStoppedByAChangeOfTheWindow() async throws {
        let gate = Gate()
        let model = Self.model(gate)
        model.show([try Self.curve()])
        await Self.isDrawnCoarsely(model, by: gate)
        let fine = try #require(model.planes.task)
        model.zoom(by: 2)
        #expect(fine.isCancelled)
        await gate.open()
        await model.settle()
        #expect(abs((Self.radius(model) ?? 0) - 3) < 1e-6)
    }

    /// As when a slider moves: the last value's drawing is kept until the new
    /// one's is ready.
    @Test func aNewValueKeepsTheDrawingUntilItsOwnIsReadyAndANewLineDoesNot() async throws {
        let gate = Gate()
        let model = Self.model(gate)
        model.show([try Self.curve(3)])
        await gate.open()
        await model.settle()
        await gate.shut()
        model.show([try Self.curve(4)])
        #expect(abs((Self.radius(model) ?? 0) - 3) < 1e-6)
        await gate.open()
        await model.settle()
        #expect(abs((Self.radius(model) ?? 0) - 4) < 1e-6)
        let line = GraphModelTests.curve(Self.id, line: "2").line
        let plane = try Self.curve(4).plane
        model.show([PlottedCurve(id: Self.id, style: CurveStyle(slot: 0), line: line, height: nil, plane: plane)])
        #expect(model.planes.drawn.isEmpty)
        await model.settle()
        model.show([])
        #expect(model.planes.drawn.isEmpty && GraphView.spoken(model).hasSuffix("No curves."))
    }

    /// A line whose function changes can come to have a height, and to have none
    /// again.
    @Test func aLineThatComesToHaveAHeightHasNoRegionLeft() async throws {
        let gate = Gate()
        let model = Self.model(gate)
        await gate.open()
        let region = try Self.curve(3, .less)
        model.show([region])
        await model.settle()
        #expect(model.planes.drawn.count == 1 && model.drawn.isEmpty)
        let height = PlottedCurve.Height(.name(GraphModel.usualName), over: GraphModel.usualName)
        model.show([PlottedCurve(id: Self.id, style: region.style, line: region.line, height: height)])
        #expect(model.planes.drawn.isEmpty)
        await model.settle()
        #expect(model.drawn.count == 1)
        model.show([region])
        #expect(model.drawn.isEmpty)
        await model.settle()
        #expect(model.planes.drawn.count == 1)
    }

    @Test func oneTooDetailedKeepsTheLastDrawingAndSaysSoUntilOneIsDrawn() async throws {
        let model = GraphModel(
            plane: { _, _ in
                // Rings nearer than any lattice can tell in all but a small window.
                { places in places.map { cos(400 * ($0.across * $0.across + $0.height * $0.height)) } }
            },
            sampler: { _, _ in { $0.map { _ in 0 } } })
        model.resize(to: CGSize(width: 400, height: 200))
        model.show([try Self.curve()])
        await model.settle()
        #expect(model.planes.drawn.isEmpty && model.isMissing(Self.id))
        #expect(model.sentence(of: Self.id) == "This is too detailed to draw here. A closer view may show it.")
        #expect(model.said == [Self.id: "This is too detailed to draw here. A closer view may show it."])
        model.zoom(by: 100)
        // It does not go before there is something in its place.
        #expect(model.sentence(of: Self.id) != nil)
        await model.settle()
        let drawn = try #require(model.planes.drawn[Self.id]?.curve)
        #expect(model.sentence(of: Self.id) == nil && !model.isMissing(Self.id) && !drawn.runs.isEmpty)
        model.zoom(by: 0.01)
        await model.settle()
        #expect(model.sentence(of: Self.id) != nil && !model.isMissing(Self.id))
        #expect(model.planes.drawn[Self.id]?.curve == drawn)
    }

    @Test func oneTheEngineCannotWorkOutSaysWhyAndIsNotAskedForAgainInThatWindow() async throws {
        let gate = Gate()
        await gate.open()
        let model = GraphModel(
            plane: { _, _ in
                { _ throws(EngineError) in
                    try await gate.pass(0)
                    throw .failed(.noSolution)
                }
            },
            sampler: { _, _ in { $0.map { _ in 0 } } })
        model.resize(to: CGSize(width: 400, height: 200))
        model.show([try Self.curve()])
        await model.settle()
        #expect(model.sentence(of: Self.id) == Sentence.noSolution.text && model.isMissing(Self.id))
        #expect(await gate.begun.count == 1)
    }
}
