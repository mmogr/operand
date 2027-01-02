import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI
import TestSupport
import Testing

@testable import Graph

/// When the graph asks for a system's solutions, and the window it opens on with them.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SystemModelTests {
    private static let size = StartingWindowTests.low
    private static let names = [GraphModel.usualName, GraphModel.upwardName]

    private static func whole(_ value: Int) -> Structure {
        .whole(WholeNumber(digits: "\(abs(value))", isNegative: value < 0)!)
    }

    /// The lines x = `across` and y = `height`, and the system they are the rows of.
    private static func system(_ across: Int, _ height: Int) throws -> ([PlottedCurve], PlottedSystem) {
        let rows = zip(names, [across, height]).map { Structure.operation(.equation, [.name($0), whole($1)]) }
        let curves = zip(names, [across, height]).enumerated().map { row, side in
            let left = Structure.operation(.add, [.name(side.0), whole(-side.1)])
            return PlottedCurve(
                id: row + 1, style: CurveStyle(slot: row), line: GraphModelTests.curve(line: "\(abs(side.1))").line,
                height: nil,
                plane: .init(left, comparison: nil))
        }
        let request = EngineRequest(
            operation: .solve, expression: .operation(.system, rows),
            arguments: [.operation(.list, names.map(Structure.name))])
        return (curves, PlottedSystem(id: 9, curves: [1, 2], request: request))
    }

    /// An engine that solves each of those.
    private static func engine(_ solved: [(Int, Int)]) throws -> ScriptedEngine {
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for (across, height) in solved {
            let request = try system(across, height).1.request
            script[request] = .result(EngineResult(.init(request.expression), check: .symbolic))
        }
        return ScriptedEngine(script: script, curve: { $0 })
    }

    private static func asked(_ engine: ScriptedEngine) async -> Int {
        await engine.events.count { if case .began = $0 { true } else { false } }
    }

    private static func marked(_ model: GraphModel, _ count: Int = 1) async {
        while model.points.count != count, !Task.isCancelled { await Task.yield() }
    }

    /// At once where the graph opens, after a rest where a system changes, never while it is
    /// off the screen, and never twice.
    @Test func aSystemIsAskedForOnceTheGraphShowsItAndAgainOnlyOnceAChangeRests() async throws {
        let engine = try Self.engine([(2, 1), (5, 1)])
        let clock = TestClock()
        let model = GraphModel(EngineQueue(engine), clock: clock)
        let (curves, system) = try Self.system(2, 1)
        model.resize(to: Self.size)
        model.show(curves, systems: [system])
        for _ in 0..<50 { await Task.yield() }
        #expect(await Self.asked(engine) == 0)
        model.appear()
        await Self.marked(model)
        // Nothing of it turns on the window, nor on being given again.
        model.pan(by: CGSize(width: 40, height: 9))
        model.show(curves, systems: [system])
        await model.settle()
        #expect(await Self.asked(engine) == 1 && model.points.count == 1)
        for across in [3, 4, 5] {
            let (curves, system) = try Self.system(across, 1)
            model.show(curves, systems: [system])
            #expect(model.points.isEmpty)
            for _ in 0..<20 { await Task.yield() }
        }
        #expect(await Self.asked(engine) == 1)
        while model.points.isEmpty, !Task.isCancelled {
            await clock.endSleeps(of: GraphMarker.rest)
            await Task.yield()
        }
        #expect(await Self.asked(engine) == 2 && model.points[0].place == .init(across: 5, height: 1))
        model.show([])
        #expect(model.points.isEmpty && model.said.isEmpty)
    }

    /// Near ones are seen in the usual window, one a little high in one that is moved, and
    /// one far off in one that shows as much as has it in it, with its dot whole.
    @Test func theGraphOpensOnTheCrossings() async throws {
        for (across, height) in [(2, 1), (2, 9), (30, 1), (-300, 4000), (0, 0)] {
            let model = GraphModel(EngineQueue(try Self.engine([(across, height)])), clock: TestClock())
            model.appear()
            model.resize(to: Self.size)
            let (curves, system) = try Self.system(across, height)
            model.show(curves, systems: [system])
            await Self.marked(model)
            let place = try #require(model.position(of: model.points[0]))
            let seen = CGRect(origin: .zero, size: Self.size).insetBy(dx: 13.9, dy: 13.9)
            #expect(seen.contains(place), "\((across, height))")
            let isNear = abs(across) < 10
            #expect(GraphModelTests.isNear(model.window.across, -10...10) == isNear, "\((across, height))")
            // No further than it has to: one of them is near the edge, or it is the usual scale.
            #expect(isNear || !seen.insetBy(dx: 30, dy: 30).contains(place), "\((across, height))")
            // A double tap shows it again.
            let window = model.window
            model.zoom(by: 7)
            model.restore()
            #expect(model.window == window)
        }
    }
}
