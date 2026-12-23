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
        let engine = try Self.engine(#"{"version":3,"heights":[1.0,null]}"#)
        #expect(try await engine.heights(Self.request) == [1, nil])
    }

    @Test func aFailureIsItsSentenceAndAnyOtherReplyTheGeneralOne() async throws {
        for (reply, sentence) in [
            (#"{"version":3,"failed":"cannot-be-sampled"}"#, Sentence.cannotBeSampled),
            // One height for two points.
            (#"{"version":3,"heights":[1.0]}"#, .couldNotDoThis),
            (#"{"version":3,"forms":[{"expression":1,"approximate":false}],"checked":"no"}"#, .couldNotDoThis),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(reply)") {
                try await Self.engine(reply).heights(Self.request)
            }
        }
        let many = HeightsRequest(
            .name(Name("x")!), of: Name("x")!, at: Array(repeating: 0, count: HeightsRequest.maximumPoints + 1))
        await #expect(throws: EngineError.failed(.tooLarge)) { try await Self.engine("").heights(many) }
    }
}
