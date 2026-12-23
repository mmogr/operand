import ExpressionCore
import TestSupport

@testable import EngineInterface

/// The requests and the engine of the tests of points marked on a curve: some
/// may take long, as slow points do.
enum PointsScript {
    static let line = RequestOwner(1)
    static let curve = RequestOwner(9)
    static let nameX = Name("x")!
    static let limit = Duration.seconds(10)
    static let points = PointsRequest(.name(nameX), of: nameX, in: [0..<1])
    static let slow = PointsRequest(.name(nameX), of: nameX, in: [2..<3])
    static let heights = HeightsRequest(.name(nameX), of: nameX, at: [1])
    static let laterHeights = HeightsRequest(.name(nameX), of: nameX, at: [2])
    static let found = EngineContract.rootOfTheLine

    static func request(_ number: Int) -> EngineRequest { EngineQueueTests.request(number) }
    static func result(_ number: Int) -> EngineResult { EngineQueueTests.result(number) }

    /// An engine that holds each request for slow points, or for all, and
    /// the lines `held`.
    static func engine(holdingPoints: Bool = false, held: ClosedRange<Int>? = nil) -> ScriptedEngine {
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for number in 1...5 {
            let reply = ScriptedEngine.Reply.result(result(number))
            script[request(number)] = held?.contains(number) == true ? .held(reply) : reply
        }
        return ScriptedEngine(
            script: script, forms: [FormsRequest(.name(nameX)): .result(result(1))], curve: { $0 },
            holdsPoints: { $0 == slow || holdingPoints }, points: { _ in .found(found) })
    }

    static func slowPoints(
        in queue: EngineQueue, of owner: RequestOwner = curve, on clock: any Clock<Duration> = TestClock()
    ) async throws -> Tried<FoundPoints> {
        try await queue.slowPoints(slow, in: queue.window(for: owner), within: limit, on: clock)
    }

    static func waits(_ line: EngineQueue.Line, in queue: EngineQueue) async throws {
        while await queue.lines[line, default: []].isEmpty {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// How many times the engine began on the slow points.
    static func tries(_ engine: ScriptedEngine) async -> Int {
        await engine.events.count { $0 == .beganPoints(slow) }
    }

    static func begins(_ count: Int, _ engine: ScriptedEngine) async throws {
        while await tries(engine) < count {
            try Task.checkCancellation()
            await Task.yield()
        }
    }
}
