import EngineInterface
import ExpressionCore
import Testing

/// An integral with a letter in it or for an end is given through the real
/// engine for every value of the letter, or says for which it holds.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct DefiniteIntegralTests {
    private static let owner = RequestOwner(1)
    private static let halfTurn = #"["constant","pi"]"#

    /// An integral in x.
    private static func integral(_ line: String, _ low: String, _ high: String) throws -> EngineRequest {
        try request("simplify", #"["integral",\#(line),"x",\#(low),\#(high)]"#, "")
    }

    private static func request(
        _ operation: String, _ expression: String, _ arguments: String
    ) throws -> EngineRequest {
        let asked = #""operation":"\#(operation)","expression":\#(expression)"#
        return try EngineRequest(encoded: Array(#"{"version":5,\#(asked),"arguments":[\#(arguments)]}"#.utf8))
    }

    private static func result(_ form: String, _ condition: String?) throws -> EngineResult {
        let form = try Structure(encoded: Array(#"{"version":1,"expression":\#(form)}"#.utf8))
        let said = try condition.map { try EngineResult.Condition.decode(in: Array($0.utf8), at: 0).condition }
        return EngineResult(.init(form), check: .numeric, onlyWhere: said)
    }

    /// Each form has no jump: its inverted tangent is of what has no pole.
    @Test func anIntegralOfWavesToALetterHoldsMoreThanATurnAway() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let turned = #"["atan",["div",["sin","a"],["add",["cos","a"],["sqrt",3],2]]]"#
        let level = #"["mul",["sqrt",["add",["pow","a",2],1]],["abs","a"]]"#
        let double = #"["mul",2,["sqrt",["add",["pow","a",2],1]],["abs","a"]]"#
        let under = #"["add",["mul",2,["pow","a",2]],\#(double),["mul",2,["pow",["sin","a"],2]]]"#
        for (line, form, condition) in [
            (
                #"["div",1,["add",2,["cos","x"]]]"#,
                #"["div",["mul",["sqrt",3],["add","a",["mul",-2,\#(turned)]]],3]"#, nil
            ),
            (
                #"["div",1,["add",["pow",["sin","x"],2],["pow","a",2]]]"#,
                #"["div",["add","a",["atan",["div",["sin",["mul",2,"a"]],\#(under)]]],\#(level)]"#,
                #"[["ne","a",0]]"#
            ),
        ] {
            let found = try await queue.submit(try Self.integral(line, "0", #""a""#), for: Self.owner).result
            #expect(try found == Self.result(form, condition), "\(line)")
        }
    }

    @Test func anIntegralOfWavesSaysWhichEndsHaveNoPoleBetweenThem() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let found = try await queue.submit(try Self.integral(#"["tan","x"]"#, "0", #""a""#), for: Self.owner).result
        let turn = #"[["lt",["lt",["div",["mul",-1,\#(Self.halfTurn)],2],"a"],["div",\#(Self.halfTurn),2]]]"#
        #expect(try found == Self.result(#"["mul",-1,["ln",["cos","a"]]]"#, turn))
        // Half a turn on this is its own inverse, which has its poles where this is 0.
        let wave = #"["div",["add",1,["mul",-1,["cos","x"]]],["add",1,["cos","x"]]]"#
        let inverted = try await queue.submit(try Self.integral(wave, "0", #""a""#), for: Self.owner).result
        let whole = #"[["lt",["lt",["mul",-1,\#(Self.halfTurn)],"a"],\#(Self.halfTurn)]]"#
        #expect(try inverted == Self.result(#"["add",["mul",-1,"a"],["mul",2,["tan",["div","a",2]]]]"#, whole))
        let over = try Self.integral(#"["tan",["add",5,["mul",-1,"x"]]]"#, "0", #"["div",\#(Self.halfTurn),2]"#)
        await #expect(throws: EngineError.failed(.doesNotConverge)) {
            try await queue.submit(over, for: Self.owner).result
        }
        // What is put in or found for a is held to that: of π/4 and each half turn from it π/4 alone is one.
        let line = #"["integral",["tan","x"],"x",0,"a"]"#
        let area = #"["eq",["integral",["pow",["cos","x"],-2],"x",0,"a"],1]"#
        for (operation, expression, arguments, error) in [
            ("substitute", line, #""a",4"#, EngineError.failed(.doesNotConverge)),
            ("solve", area, #""a""#, EngineError.failed(.checkFailed)),
        ] {
            await #expect(throws: error, "\(operation)") {
                try await queue.submit(try Self.request(operation, expression, arguments), for: Self.owner).result
            }
        }
    }
}
