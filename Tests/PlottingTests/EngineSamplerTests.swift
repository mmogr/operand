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

    /// And the newest window to ask is the one that is finished, as a curve's.
    @Test func aPlaneSamplersCallAsksForBothCoordinatesOfEachPlace() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        let (queue, nameY, nameA) = (EngineQueue(engine), Name("y")!, Name("a")!)
        let line = Structure.operation(.mul, [.name(nameA), .name(Self.nameX), .name(nameY)])
        let older = await queue.sampler(of: line, over: Self.nameX, and: nameY, values: [nameA: 2], for: Self.owner)
        let newer = await queue.sampler(of: line, over: Self.nameX, and: nameY, values: [nameA: 2], for: Self.owner)
        let places = [Curve.Point(across: 1, height: 3), Curve.Point(across: 2, height: 4)]
        #expect(try await newer(places) == [1, 2])
        let asked = HeightsRequest(
            line, of: Self.nameX, values: [nameA: 2], at: [1, 2], upward: .init(of: nameY, [3, 4]))
        #expect(await engine.events == [.beganHeights(asked), .endedHeights(asked)])
        await #expect(throws: EngineError.superseded) { try await older(places) }
    }

    /// 401 nodes may be asked for at 997 places a request.
    @Test func aLongExpressionIsAskedForAtFewerPlacesARequest() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        let (queue, nameY) = (EngineQueue(engine), Name("y")!)
        let sum = Structure.operation(.add, Array(repeating: .name(Self.nameX), count: 400))
        let sampler = await queue.sampler(of: sum, over: Self.nameX, and: nameY, for: Self.owner)
        let places = (0..<2_000).map { Curve.Point(across: Double($0), height: 1) }
        #expect(try await sampler(places) == places.map(\.across))
        let requests = [0..<997, 997..<1_994, 1_994..<2_000].map { range in
            HeightsRequest(
                sum, of: Self.nameX, at: places[range].map(\.across),
                upward: .init(of: nameY, places[range].map(\.height)))
        }
        #expect(await engine.events == requests.flatMap { [.beganHeights($0), .endedHeights($0)] })
    }

    /// A call that takes three requests ends with the first that fails, and at
    /// the next one when it is cancelled or a newer window has asked.
    @Test func aCallOfSeveralRequestsEndsWhereOneOfThemDoes() async throws {
        let (nameY, places) = (Name("y")!, (0..<2_000).map { Curve.Point(across: Double($0), height: 1) })
        let sum = Structure.operation(.add, Array(repeating: .name(Self.nameX), count: 400))
        let requests = [0..<997, 997..<1_994, 1_994..<2_000].map { range in
            HeightsRequest(
                sum, of: Self.nameX, at: places[range].map(\.across),
                upward: .init(of: nameY, places[range].map(\.height)))
        }
        for end in [EngineError.failed(.couldNotDoThis), .cancelled, .superseded] {
            let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
            let queue = EngineQueue(engine)
            let sampler = await queue.sampler(of: sum, over: Self.nameX, and: nameY, for: Self.owner)
            let call = Task { try await sampler(places) }
            await engine.wait(for: .beganHeights(requests[0]))
            if end == .failed(.couldNotDoThis) { await engine.load(.failed(.couldNotDoThis)) }
            if end == .cancelled { call.cancel() }
            if end == .superseded {
                let newer = await queue.sampler(of: sum, over: Self.nameX, and: nameY, for: Self.owner)
                // One that is refused before the engine has it has asked.
                await #expect(throws: EngineError.failed(.tooLarge)) {
                    try await newer([Curve.Point(across: .infinity, height: 0)])
                }
            }
            // All of them, so that where the next is asked for the test fails
            // and does not wait for ever.
            for request in requests { await engine.release(request) }
            await #expect(throws: end) { try await call.value }
            #expect(await !engine.events.contains(.beganHeights(requests[1])), "\(end)")
        }
    }
}
