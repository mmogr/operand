import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// What a line asks once a call or a name in it is replaced by what it
/// stands for is answered by the real engine, and an answer with a negative
/// coefficient is drawn with the number whole: 1 − 2x, and not 1 − 1 × 2x.
/// The worksheet's tests hold that the lines ask these requests
/// (`CallExample`, `CoefficientExample`).
@Suite(.serialized, .timeLimit(.minutes(5)))
struct FunctionCallTests {
    @Test func aCallInsideAnIntegralAndInAnEquationIsWorkedOutByTheRealEngine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for example in [try CallExample.integral(), try CallExample.equation()] {
            let result = try await queue.submit(example.request, for: RequestOwner(1)).result
            #expect(result.forms.first?.expression == example.result, "\(example.request.operation)")
        }
    }

    @Test func aNegativeCoefficientFromTheRealEngineIsDrawnWhole() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for example in [try CoefficientExample.typed(), try CoefficientExample.worked()] {
            let result = try await queue.submit(example.request, for: RequestOwner(1)).result
            let form = try #require(result.forms.first).expression
            #expect(form == (try Structure(encoded: Array(#"{"version":1,"expression":\#(example.answer)}"#.utf8))))
            let tree = try ExpressionTree(writing: form, ids: IdentitySource())
            #expect(tree.root.nodes.map(\.kind) == example.drawn)
        }
    }
}
