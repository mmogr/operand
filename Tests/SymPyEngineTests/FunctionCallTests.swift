import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// What a line that calls a function asks, once the call is replaced by what
/// the function gives, is answered by the real engine. The worksheet's tests
/// hold that the lines ask these requests (`CallExample`).
@Suite(.serialized, .timeLimit(.minutes(5)))
struct FunctionCallTests {
    @Test func aCallInsideAnIntegralAndInAnEquationIsWorkedOutByTheRealEngine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for example in [try CallExample.integral(), try CallExample.equation()] {
            let result = try await queue.submit(example.request, for: RequestOwner(1)).result
            #expect(result.forms.first?.expression == example.result, "\(example.request.operation)")
        }
    }
}
