import EngineInterface
import ExpressionCore
import Testing

/// An integral of a line that is real is given through the real engine in a
/// form that is real, and is written with no i.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct RealFormTests {
    private static let owner = RequestOwner(1)
    private static let squares = #"["add",["pow","x",2],["pow","a",2]]"#
    private static let less = #"["add",["pow","a",2],["mul",-1,["pow","x",2]]]"#

    private static func result(
        _ operation: String, _ expression: String, _ arguments: String
    ) async throws -> EngineResult {
        let asked = #""operation":"\#(operation)","expression":\#(expression),"arguments":[\#(arguments)]"#
        let request = try EngineRequest(encoded: Array(#"{"version":5,\#(asked)}"#.utf8))
        return try await EngineQueue(EngineContractTests.engine).submit(request, for: owner).result
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    @Test func anIntegralOfARealLineIsWrittenWithNoI() async throws {
        for (line, form, check) in [
            (#"["div",1,\#(Self.squares)]"#, #"["div",["atan",["div","x","a"]],"a"]"#, EngineResult.Check.symbolic),
            (#"["div",1,["sqrt",\#(Self.less)]]"#, #"["asin",["div","x",["abs","a"]]]"#, .numeric),
            // An answer that is real is as it was.
            (#"["div",1,["add","x",["mul",-1,"a"]]]"#, #"["ln",["add",["mul",-1,"a"],"x"]]"#, .symbolic),
        ] {
            let found = try await Self.result("integrate", line, #""x""#)
            #expect(found == EngineResult(.init(try Self.structure(form)), check: check), "\(form)")
        }
        let between = #"["integral",["div",1,\#(Self.squares)],"x",0,1]"#
        let form = try Self.structure(#"["div",["atan",["div",1,"a"]],"a"]"#)
        #expect(try await Self.result("simplify", between, "") == EngineResult(.init(form), check: .numeric))
    }
}
