import EngineHost
import EngineInterface
import ExpressionCore
import Testing

/// What the hosted engine gives for a request for a curve's heights, for
/// each reply it can be sent, over a scripted interpreter.
@Suite(.timeLimit(.minutes(1)))
struct HostedHeightsTests {
    private static let request = HeightsRequest(.name(Name("x")!), of: Name("x")!, at: [1, -1])

    private static func engine(_ reply: String) throws -> HostedEngine {
        let interpreter = ScriptedInterpreter(script: [try request.encoded(): .bytes(Array(reply.utf8))])
        return HostedEngineTests.engine(interpreter)
    }

    @Test func theHeightsAreTheReplys() async throws {
        let engine = try Self.engine(#"{"version":6,"heights":[1.0,null]}"#)
        #expect(try await engine.heights(Self.request) == [1, nil])
    }

    @Test func aFailureIsItsSentenceAndAnyOtherReplyTheGeneralOne() async throws {
        for (reply, sentence) in [
            (#"{"version":6,"failed":"cannot-be-sampled"}"#, Sentence.cannotBeSampled),
            // One height for two points.
            (#"{"version":6,"heights":[1.0]}"#, .couldNotDoThis),
            (
                #"{"version":6,"cases":[{"checked":"no","forms":[{"expression":1,"approximate":false}]}]}"#,
                .couldNotDoThis
            ),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(reply)") {
                try await Self.engine(reply).heights(Self.request)
            }
        }
        let many = HeightsRequest(
            .name(Name("x")!), of: Name("x")!, at: Array(repeating: 0, count: HeightsRequest.maximumPoints + 1))
        await #expect(throws: EngineError.failed(.tooLarge)) { try await Self.engine("").heights(many) }
    }

    /// Heights the interpreter has are left to end, but none it has not been
    /// given is sent.
    @Test func heightsCancelledWhileTheEngineLoadsAreNeverSent() async throws {
        let interpreter = ScriptedInterpreter(holdsStart: true)
        let queue = EngineQueue(HostedEngineTests.engine(interpreter))
        let window = await queue.window(for: RequestOwner(1))
        let heights = Task { try await queue.heights(Self.request, in: window) }
        try await eventually { interpreter.holdsStart }
        heights.cancel()
        // It ends though the engine is loading still.
        await #expect(throws: EngineError.cancelled) { try await heights.value }
        interpreter.finishStarting()
        try await eventually { await queue.state == .ready }
        #expect(interpreter.events == [.started])
    }
}
