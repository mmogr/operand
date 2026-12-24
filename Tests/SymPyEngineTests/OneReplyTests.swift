import EngineInterface
import ExpressionCore
import Testing

/// A request has one reply whatever process answers it, from the real
/// engine: each run of these tests starts the interpreter afresh, as a
/// launch of the app does.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct OneReplyTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// √(x²) of a number that is not real came back as it was, as the number
    /// and as minus the number, from one process to the next: SymPy asked
    /// the facts that settle it in an order it drew anew in each. Each of
    /// these two is the number: one has its real part above 0, and the
    /// other is i times a number above 0.
    @Test func aReplyThatTurnedOnTheOrderSymPyDrewIsTheSameInEveryProcess() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        // acosh(1 − 10⁻¹⁰) and atanh(1 + 10⁻¹⁰), neither of them real.
        let below = #"["acosh",["add",1,["mul",-1,["pow",10,-10]]]]"#
        let above = #"["atanh",["add",1,["decimal",1,10]]]"#
        let simplify = EngineRequest(
            operation: .simplify, expression: try Self.structure(#"["sqrt",["pow",\#(below),2]]"#), arguments: [])
        let substitute = EngineRequest(
            operation: .substitute, expression: try Self.structure(#"["sqrt",["pow","x",2]]"#),
            arguments: [try Self.structure(#""x""#), try Self.structure(above)])
        for (request, found) in [
            (simplify, #"["acosh",["div",9999999999,10000000000]]"#),
            (substitute, #"["atanh",["div",10000000001,10000000000]]"#),
        ] {
            // Asked twice: what the first left behind does not change the second.
            for _ in 0..<2 {
                let result = try await queue.submit(request, for: Self.owner).result
                #expect(
                    result.forms.first == EngineResult.Form(try Self.structure(found), isApproximate: false),
                    "\(found)")
            }
        }
    }
}
