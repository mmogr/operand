import EngineInterface
import ExpressionCore
import Testing

/// A derivative comes through the real engine as it is written by hand, where
/// that is shorter, and says which value what cancels leaves out.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct DerivativeTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func derivative(of line: String) throws -> EngineRequest {
        let asked = #""operation":"differentiate","expression":\#(line),"arguments":["x"]"#
        return try EngineRequest(encoded: Array(#"{"version":6,\#(asked)}"#.utf8))
    }

    @Test func aDerivativeIsOneQuotientWithWhatCancelsCancelled() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let bracket = #"["add",["mul",3,"x"],-4]"#
        for (line, form) in [
            (#"["div",["add","x",1],["add","x",2]]"#, #"["div",1,["pow",["add","x",2],2]]"#),
            (#"["div",["add",["mul",2,"x"],1],\#(bracket)]"#, #"["div",-11,["pow",\#(bracket),2]]"#),
            (#"["asin",["div","x",2]]"#, #"["div",1,["sqrt",["add",4,["mul",-1,["pow","x",2]]]]]"#),
            // One that is short already stays as it is.
            (#"["mul","x",["exp","x"]]"#, #"["add",["mul","x",["exp","x"]],["exp","x"]]"#),
        ] {
            let result = try await queue.submit(try Self.derivative(of: line), for: Self.owner).result
            #expect(result == EngineResult(.init(try Self.structure(form)), check: .unchecked), "\(line)")
        }
    }

    @Test func aDerivativeSaysWhichValueWhatCancelsLeavesOut() async throws {
        let line = try Self.derivative(of: #"["atan",["div",1,"x"]]"#)
        let result = try await EngineQueue(EngineContractTests.engine).submit(line, for: Self.owner).result
        let said = try EngineResult.Condition.decode(in: Array(#"[["ne","x",0]]"#.utf8), at: 0).condition
        let form = try Self.structure(#"["div",-1,["add",["pow","x",2],1]]"#)
        #expect(result == EngineResult(.init(form), check: .unchecked, onlyWhere: said))
    }
}
