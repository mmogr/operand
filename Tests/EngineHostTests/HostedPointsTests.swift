import EngineHost
import EngineInterface
import ExpressionCore
import Testing

/// What the hosted engine gives for a request for the points marked on a
/// curve, for each reply it can be sent, over a scripted interpreter.
@Suite(.timeLimit(.minutes(1)))
struct HostedPointsTests {
    private static let nameX = Name("x")!
    private static let request = PointsRequest(.name(nameX), of: nameX, in: [-1..<1, 1..<2])

    private static func found(_ reply: String) async throws -> FoundPoints {
        let interpreter = ScriptedInterpreter(script: [try request.encoded(): .bytes(Array(reply.utf8))])
        return try await HostedEngineTests.engine(interpreter).points(request)
    }

    @Test func thePointsAreTheReplys() async throws {
        let zero = #"{"forms":[{"expression":0,"approximate":false}],"checked":"symbolically"}"#
        let result = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
        #expect(
            try await Self.found(
                #"{"version":3,"looked":1,"points":[{"kinds":["root"],"across":\#(zero),"height":\#(zero)}]}"#)
                == FoundPoints([CurvePoint([.root], across: result, height: result)], looked: 1))
    }

    @Test func aFailureIsItsSentenceAndAReplyThatLookedInNoPlaceOrInTooManyIsTheGeneralOne() async throws {
        for (reply, sentence) in [
            (#"{"version":3,"failed":"cannot-be-marked"}"#, Sentence.cannotBeMarked),
            (#"{"version":3,"looked":0,"points":[]}"#, .couldNotDoThis),
            (#"{"version":3,"looked":3,"points":[]}"#, .couldNotDoThis),
            (#"{"version":3,"heights":[1.0]}"#, .couldNotDoThis),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(reply)") { try await Self.found(reply) }
        }
        let empty = PointsRequest(.name(Self.nameX), of: Self.nameX, in: [1..<1])
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await HostedEngineTests.engine(ScriptedInterpreter()).points(empty)
        }
    }
}
