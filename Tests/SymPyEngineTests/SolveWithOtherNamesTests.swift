import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation that divides by something with a name in it other than
/// the one it is solved for, as a formula does, through the real engine: its
/// roots, and what is said where one is none at some values of the names.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct SolveWithOtherNamesTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String, for name: String) throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try structure(equation), arguments: [try structure(#""\#(name)""#)])
    }

    @Test func aFormulaIsSolvedForANameBeneathALine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let lens = #"["eq",["div",1,"f"],["add",["div",1,"u"],["div",1,"v"]]]"#
        for (equation, name, root) in [
            (#"["eq",["div","a","x"],3]"#, "x", #"["div","a",3]"#),
            (#"["eq","R",["div","V","I"]]"#, "I", #"["div","V","R"]"#),
            (lens, "f", #"["div",["mul","u","v"],["add","u","v"]]"#),
            (lens, "u", #"["div",["mul","f","v"],["add",["mul",-1,"f"],"v"]]"#),
            (lens, "v", #"["div",["mul","f","u"],["add",["mul",-1,"f"],"u"]]"#),
            // Solved before, with nothing said of a or I, or of a where it is in an exponent.
            (#"["eq",["div","x","a"],3]"#, "x", #"["mul",3,"a"]"#),
            (#"["eq","R",["div","V","I"]]"#, "V", #"["mul","I","R"]"#),
            (#"["eq",["pow","x",["div","a","a"]],"b"]"#, "x", #""b""#),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: name), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            #expect(
                result == EngineResult(form, check: .symbolic, remark: .notWhereItDividesByZero),
                "\(equation) for \(name)")
        }
    }

    @Test func nothingIsSaidWhereEachRootWithAValueIsOne() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (equation, root) in [
            (#"["eq",["div",1,"x"],"a"]"#, #"["div",1,"a"]"#), (#"["eq",["mul","a","x"],3]"#, #"["div",3,"a"]"#),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: "x"), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(#"["eq","x",\#(root)]"#))
            #expect(result == EngineResult(form, check: .symbolic), "\(equation)")
        }
        // 1/x + x = a has two roots, and 0 is neither at any a.
        let both = try await queue.submit(
            try Self.solve(#"["eq",["add",["div",1,"x"],"x"],"a"]"#, for: "x"), for: Self.owner
        ).result
        guard case .operation(.list, let roots) = both.forms.first?.expression else {
            Issue.record("the roots are not a list")
            return
        }
        #expect(roots.count == 2)
        #expect(both.remark == nil)
    }

    @Test func aRootOfTheVariableEqualToANameIsRefused() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(try Self.solve(#"["eq",["sqrt","x"],"a"]"#, for: "x"), for: Self.owner).result
        }
    }
}
