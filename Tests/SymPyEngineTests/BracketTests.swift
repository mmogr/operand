import EngineInterface
import ExpressionCore
import Testing

/// The integral of a power of a bracket comes through the real engine with
/// the bracket kept, and says which letter it divides by.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct BracketTests {
    private static let owner = RequestOwner(1)
    private static let line = #"["add",["mul",2,"x"],3]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func result(
        _ operation: String, _ line: String, _ argument: String = ""
    ) async throws -> EngineResult {
        let asked = #""operation":"\#(operation)","expression":\#(line),"arguments":[\#(argument)]"#
        let request = try EngineRequest(encoded: Array(#"{"version":5,\#(asked)}"#.utf8))
        return try await EngineQueue(EngineContractTests.engine).submit(request, for: Self.owner).result
    }

    @Test func theIntegralOfAPowerOfABracketKeepsTheBracket() async throws {
        let cube = #"["add",["pow","x",3],4]"#
        for (line, form) in [
            (#"["pow",\#(Self.line),4]"#, #"["div",["pow",\#(Self.line),5],10]"#),
            (#"["mul",["pow","x",2],["pow",\#(cube),6]]"#, #"["div",["pow",\#(cube),7],21]"#),
        ] {
            let expected = EngineResult(.init(try Self.structure(form)), check: .symbolic)
            #expect(try await Self.result("integrate", line, #""x""#) == expected, "\(line)")
            #expect(try await Self.result("simplify", #"["integral",\#(line),"x"]"#) == expected, "\(line)")
        }
        let between = try await Self.result("simplify", #"["integral",["pow",\#(Self.line),4],"x",0,1]"#)
        #expect(between == EngineResult(.init(try Self.structure(#"["div",1441,5]"#)), check: .unchecked))
    }

    @Test func oneWithALetterBeforeTheVariableSaysThatItIsNot0() async throws {
        let bracket = #"["add",["mul","a","x"],"b"]"#
        let said = try EngineResult.Condition.decode(in: Array(#"[["ne","a",0]]"#.utf8), at: 0).condition
        let form = try Self.structure(#"["div",["pow",\#(bracket),5],["mul",5,"a"]]"#)
        #expect(
            try await Self.result("integrate", #"["pow",\#(bracket),4]"#, #""x""#)
                == EngineResult(.init(form), check: .symbolic, onlyWhere: said))
        // With 0 for the letter, as a slider gives it, the line is b⁴.
        let at0 = #"["pow",["add",["mul",0,"x"],"b"],4]"#
        #expect(
            try await Self.result("integrate", at0, #""x""#)
                == EngineResult(.init(try Self.structure(#"["mul",["pow","b",4],"x"]"#)), check: .symbolic))
    }
}
