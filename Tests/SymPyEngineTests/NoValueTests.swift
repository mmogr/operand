import EngineInterface
import ExpressionCore
import Testing

/// An expression that holds a part with no value has none, from the real
/// engine, and ∞ that is typed is still a number to work with.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct NoValueTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func simplify(_ expression: String) throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try structure(expression), arguments: [])
    }

    @Test func whatHoldsAPartWithNoValueHasNone() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (expression, sentence) in [
            // 1/(√7 + 6/0) and 1/tan(π/2), each of which SymPy makes 0.
            (#"["div",1,["add",["sqrt",7],["div",6,0]]]"#, Sentence.notDefined),
            (#"["div",1,["tan",["div",["constant","pi"],2]]]"#, .notDefined),
            // atanh 1, which SymPy makes ∞, and 1 over it, which it makes 0.
            (#"["atanh",1]"#, .notFinite),
            (#"["div",1,["atanh",1]]"#, .notFinite),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(expression)") {
                try await queue.submit(try Self.simplify(expression), for: Self.owner).result
            }
        }
        // Substitute π/2 for x in 1/tan x, which SymPy makes 0.
        let substitute = EngineRequest(
            operation: .substitute, expression: try Self.structure(#"["div",1,["tan","x"]]"#),
            arguments: [try Self.structure(#""x""#), try Self.structure(#"["div",["constant","pi"],2]"#)])
        await #expect(throws: EngineError.failed(.notDefined)) {
            try await queue.submit(substitute, for: Self.owner).result
        }
    }

    @Test func whatALimitOrASumComesToIsHeldAsATypedPartIs() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let infinity = #"["constant","infinity"]"#
        let limit = #"["limit",["div",1,["pow","x",2]],"x",0]"#
        let sum = #"["sum",["div",1,"n"],"n",1,\#(infinity)]"#
        let small = #"["limit",["exp",["mul",-1,"x"]],"x",\#(infinity)]"#
        for (expression, sentence) in [
            // 0·lim 1/x² at 0, and the sum of 1/n less itself, each of which SymPy makes 0,
            // and lim e⁻ˣ at ∞ over itself, which it makes 1.
            (#"["mul",0,\#(limit)]"#, Sentence.notDefined),
            (#"["add",\#(sum),["mul",-1,\#(sum)]]"#, .doesNotConverge),
            (#"["div",\#(small),\#(small)]"#, .notDefined),
        ] {
            await #expect(throws: EngineError.failed(sentence), "\(expression)") {
                try await queue.submit(try Self.simplify(expression), for: Self.owner).result
            }
        }
        let alone = try await queue.submit(
            EngineRequest(operation: .limit, expression: try Self.structure(limit), arguments: []), for: Self.owner
        ).result
        #expect(alone.forms.first == EngineResult.Form(try Self.structure(infinity), isApproximate: false))
    }

    @Test func infinityThatIsTypedOrIsALimitsAnswerIsWorkedWith() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let infinity = #"["constant","infinity"]"#
        for (expression, found) in [
            (#"["div",1,\#(infinity)]"#, "0"), (#"["add",\#(infinity),1]"#, infinity),
            (#"["div",1,["limit",["div",1,["pow","x",2]],"x",0]]"#, "0"),
        ] {
            let result = try await queue.submit(try Self.simplify(expression), for: Self.owner).result
            #expect(
                result.forms.first == EngineResult.Form(try Self.structure(found), isApproximate: false),
                "\(expression)")
        }
    }
}
