import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation that divides by something with a name in it other than
/// the one it is solved for, or has the one it is solved for under a square
/// root, as a formula does, through the real engine: its roots, and what is
/// said where one is none at some values of the names.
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
                result == EngineResult(form, check: .symbolic, remark: [.notWhereItDividesByZero]),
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
        #expect(both.remark.isEmpty)
    }

    /// The roots of `equation` for `name`, and what is said of them.
    private static func roots(
        _ equation: String, for name: String, in queue: EngineQueue
    ) async throws -> (listed: [Structure], remark: EngineResult.Remark) {
        let result = try await queue.submit(try solve(equation, for: name), for: owner).result
        #expect(result.check == .symbolic && result.forms.first?.isApproximate == false, "\(equation)")
        guard case .operation(.list, let listed) = result.forms.first?.expression else {
            return ([], result.remark)
        }
        return (listed, result.remark)
    }

    @Test func aRateIsSolvedForWithThePlainRootFirst() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let ratio = #"["div","A","P"]"#
        let monthly = #"["pow",["add",1,["div","r",12]],12]"#
        for (equation, name, count, plain) in [
            (#"["eq","A",["mul","P",["pow",["add",1,"r"],5]]]"#, "r", 5, #"["add",["root",\#(ratio),5],-1]"#),
            (#"["eq","A",["mul","P",\#(monthly)]]"#, "r", 12, #"["add",["mul",12,["root",\#(ratio),12]],-12]"#),
            (#"["eq",["pow","x",2],"a"]"#, "x", 2, #"["sqrt","a"]"#),
            (#"["eq",["pow",["add","b",["mul",-1,"x"]],2],"a"]"#, "x", 2, #"["add",["sqrt","a"],"b"]"#),
        ] {
            let found = try await Self.roots(equation, for: name, in: queue)
            #expect(found.listed.count == count && found.remark.isEmpty, "\(equation)")
            #expect(found.listed.first == (try Self.structure(#"["eq","\#(name)",\#(plain)]"#)), "\(equation)")
        }
    }

    @Test func rootsTooLongToListAreSaidToBeLeftOut() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (line, remark) in [
            (#"["div","r",12]"#, [.othersLeftOut] as EngineResult.Remark),
            (#"["div","r","m"]"#, [.othersLeftOut, .notWhereItDividesByZero]),
        ] {
            let equation = #"["eq","A",["mul","P",["pow",["add",1,\#(line)],360]]]"#
            let found = try await Self.roots(equation, for: "r", in: queue)
            #expect(found.listed.count == 2 && found.remark == remark, "\(line)")
        }
    }

    @Test func aPowerThatIsToBeZeroHasOneRootThatIsConfirmed() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let line = #"["add",1,["div","r","m"]]"#
        for (equation, name, root, remark) in [
            (#"["eq",["pow",["add","x",["mul",-1,"a"]],2],0]"#, "x", #""a""#, [] as EngineResult.Remark),
            (#"["eq",["pow",["add","x","b"],5],0]"#, "x", #"["mul",-1,"b"]"#, []),
            (
                #"["eq",["mul","P",["pow",\#(line),12]],0]"#, "r", #"["mul",-1,"m"]"#, [.notWhereItDividesByZero]
            ),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: name), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            #expect(result == EngineResult(form, check: .symbolic, remark: remark), "\(equation) for \(name)")
        }
    }

    @Test func aFormulaIsSolvedForANameUnderASquareRoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let swing = #"["eq","T",["mul",2,["constant","pi"],["sqrt",["div","L","g"]]]]"#
        let four = #"["mul",4,["pow",["constant","pi"],2]"#
        for (equation, name, root, remark) in [
            (#"["eq",["sqrt","x"],"a"]"#, "x", #"["pow","a",2]"#, [.notWhereARootIsNegative] as EngineResult.Remark),
            (
                #"["eq","v",["sqrt",["mul",2,"g","h"]]]"#, "h", #"["div",["pow","v",2],["mul",2,"g"]]"#,
                [.notWhereARootIsNegative]
            ),
            (
                #"["eq","f",["div",1,["mul",2,["constant","pi"],["sqrt",["mul","L","C"]]]]]"#, "C",
                #"["div",1,\#(four),"L",["pow","f",2]]]"#, [.notWhereARootIsNegative]
            ),
            (
                swing, "L", #"["div",["mul",["pow","T",2],"g"],\#(four)]]"#,
                [.notWhereItDividesByZero, .notWhereARootIsNegative]
            ),
            (
                swing, "g", #"["div",\#(four),"L"],["pow","T",2]]"#,
                [.notWhereItDividesByZero, .notWhereARootIsNegative]
            ),
            // Given before, with nothing said of a where it is i.
            (
                #"["eq",["sqrt","x"],["pow","a",2]]"#, "x", #"["pow","a",4]"#, [.notWhereARootIsNegative]
            ),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: name), for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            #expect(result == EngineResult(form, check: .symbolic, remark: remark), "\(equation) for \(name)")
        }
        // c = √(a² + b²) has two roots.
        let both = try await queue.submit(
            try Self.solve(#"["eq","c",["sqrt",["add",["pow","a",2],["pow","b",2]]]]"#, for: "a"), for: Self.owner
        ).result
        guard case .operation(.list, let roots) = both.forms.first?.expression else {
            Issue.record("the roots are not a list")
            return
        }
        #expect(roots.count == 2)
        #expect(both.remark == [.notWhereARootIsNegative])
    }

    @Test func aSquareRootThatIsToBeANumberIsSettledOnceForAll() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let result = try await queue.submit(
            try Self.solve(#"["eq",["sqrt",["mul","a","x"]],3]"#, for: "x"), for: Self.owner
        ).result
        let form = EngineResult.Form(try Self.structure(#"["eq","x",["div",9,"a"]]"#))
        #expect(result == EngineResult(form, check: .symbolic))
        await #expect(throws: EngineError.failed(.noSolution)) {
            try await queue.submit(
                try Self.solve(#"["eq",["sqrt",["mul","a","x"]],-3]"#, for: "x"), for: Self.owner
            ).result
        }
    }

    @Test func aNameUnderTwoRootsOrInsideAndOutsideOneIsRefused() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for equation in [
            #"["eq",["add",["sqrt","x"],["sqrt",["add","x","a"]]],"b"]"#,
            #"["eq",["sqrt","x"],["add","x",["mul",-1,"a"]]]"#,
        ] {
            await #expect(throws: EngineError.failed(.cannotSolve), "\(equation)") {
                try await queue.submit(try Self.solve(equation, for: "x"), for: Self.owner).result
            }
        }
    }
}
