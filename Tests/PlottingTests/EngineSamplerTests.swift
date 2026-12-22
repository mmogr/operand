import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Plotting

/// A curve sampled through the engine's queue, over an engine that gives a
/// Swift function's heights.
@Suite(.timeLimit(.minutes(1)))
struct EngineSamplerTests {
    private static let nameX = Name("x")!
    private static let owner = RequestOwner(9)

    private static func reciprocal(_ value: Double) -> Double? { value == 0 ? nil : 1 / value }

    /// Requests for results made at every turn of a curve hold it up and do
    /// not stop it.
    @Test func aCurveIsWholeThoughLinesAskForResultsAllTheWhile() async throws {
        let request = EngineRequest(operation: .simplify, expression: .name(Self.nameX), arguments: [])
        let result = EngineResult(.init(.name(Self.nameX)), check: .unchecked)
        let engine = ScriptedEngine(script: [request: .result(result)], curve: Self.reciprocal)
        let queue = EngineQueue(engine)
        let lines = Task {
            for number in 0..<50 { _ = try await queue.submit(request, for: RequestOwner(number % 3)).result }
        }
        let window = try #require(PlotWindow(across: -10...10, upward: -5...5))
        let sampler = await queue.sampler(of: .name(Self.nameX), over: Self.nameX, for: Self.owner)
        let curve = try await Curve.sampled(in: window, by: sampler)
        try await lines.value
        #expect(curve == (try await ScriptedSampler.curve(Self.reciprocal)))
        #expect(curve.runs.count == 2)
        #expect(await engine.mostAtOnce == 1)
    }

    /// Neither window's task is cancelled. The older is held after its first
    /// call until the newer has made its own first, and then calls again.
    @Test func anOlderWindowsNextCallLeavesTheNewersCurveWhole() async throws {
        let shifted: @Sendable (Double) -> Double? = { $0 == 0.3 ? nil : 1 / ($0 - 0.3) }
        let queue = EngineQueue(ScriptedEngine(curve: shifted))
        let holds = [Hold(), Hold()]
        let ranges = [-10.0...10, -9.0...11]
        var curves: [Task<Curve, any Error>] = []
        for (hold, across) in zip(holds, ranges) {
            let window = try #require(PlotWindow(across: across, upward: -5...5))
            let sampler = await queue.sampler(of: .name(Self.nameX), over: Self.nameX, for: Self.owner)
            curves.append(Task { try await Curve.sampled(in: window, by: hold.afterTheFirstCall(of: sampler)) })
            await hold.reached()
        }
        await holds[0].release()
        await #expect(throws: EngineError.superseded) { try await curves[0].value }
        await holds[1].release()
        #expect(try await curves[1].value == ScriptedSampler.curve(across: ranges[1], shifted))
    }

    @Test func eachCallAsksForTheExpressionWithTheValuesOfItsNames() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        let slope = Name("a")!
        let line = Structure.operation(.mul, [.name(slope), .name(Self.nameX)])
        let sampler = await EngineQueue(engine).sampler(
            of: line, over: Self.nameX, values: [slope: 2], for: Self.owner)
        #expect(try await sampler([1, 2]) == [1, 2])
        let asked = HeightsRequest(line, of: Self.nameX, values: [slope: 2], at: [1, 2])
        #expect(await engine.events == [.beganHeights(asked), .endedHeights(asked)])
    }
}
