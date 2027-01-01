import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation that divides by something with a name in it other than
/// the one it is solved for, or has the one it is solved for under a square
/// root or in an exponent, as a formula does, through the real engine: its
/// roots, and what is said of the names where one is none at some values of them.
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

    /// What is said of the names, from its encoded form.
    private static func condition(_ encoded: String) throws -> EngineResult.Condition {
        try EngineResult.Condition.decode(in: Array(encoded.utf8), at: 0, .before).condition
    }

    @Test func anAnswerSaysExactlyWhereItHolds() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let half = #"["div",["constant","pi"],2]"#
        let less = #"["div",["mul",-1,["constant","pi"]],2]"#
        let growth = #"["eq","A",["mul","P",["pow",["add",1,"r"],"t"]]]"#
        let real: EngineResult.Remark = [.realSolutionsOnly]
        for (equation, name, solutions, remark, condition) in [
            (
                growth, "t", #"["eq","t",["div",["ln",["div","A","P"]],["ln",["add","r",1]]]]"#, real,
                #"[["gt",["div","A","P"],0],["gt",["add","r",1],0],["ne","r",0]]"#
            ),
            (
                #"["eq",["abs",["add","x",["mul",-1,"a"]]],"b"]"#, "x",
                #"["list",["eq","x",["add","a",["mul",-1,"b"]]],["eq","x",["add","a","b"]]]"#, real,
                #"[["ge","b",0]]"#
            ),
            (
                #"["eq",["asin","x"],"a"]"#, "x", #"["eq","x",["sin","a"]]"#, [],
                #"[["le",["le",\#(less),"a"],\#(half)]]"#
            ),
            (
                #"["eq",["acos","x"],"a"]"#, "x", #"["eq","x",["cos","a"]]"#, [],
                #"[["le",["le",0,"a"],["constant","pi"]]]"#
            ),
            (
                #"["eq",["atan","x"],"a"]"#, "x", #"["eq","x",["tan","a"]]"#, [],
                #"[["lt",["lt",\#(less),"a"],\#(half)]]"#
            ),
            (
                #"["eq",["pow","a","x"],"b"]"#, "x", #"["eq","x",["div",["ln","b"],["ln","a"]]]"#, real,
                #"[["gt","b",0],["gt","a",0],["ne","a",1]]"#
            ),
            (
                #"["eq",["div",["add","x",["mul",-1,"a"]],["add","x",-1]],0]"#, "x", #"["eq","x","a"]"#, [],
                #"[["ne","a",1]]"#
            ),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: name), for: Self.owner).result.first
            #expect(result.forms.first?.expression == (try Self.structure(solutions)), "\(equation)")
            #expect(result.remark == remark, "\(equation)")
            #expect(result.onlyWhere == (try Self.condition(condition)), "\(equation)")
        }
        // ln x = a has a solution at every real a, and nothing is said of it.
        let logarithm = try await queue.submit(
            try Self.solve(#"["eq",["ln","x"],"a"]"#, for: "x"), for: Self.owner
        ).result
        #expect(logarithm.remark.isEmpty && logarithm.onlyWhere == nil && logarithm.isWhole)
        // x·|x| = a has √a where a ≥ 0 and −√(−a) where a ≤ 0, so the name alone is given.
        let either = try await queue.submit(
            try Self.solve(#"["eq",["mul",["abs","x"],"x"],"a"]"#, for: "x"), for: Self.owner
        ).result
        #expect(either.onlyWhere == (try Self.condition(#"["a"]"#)))
    }

    @Test func aFormulaIsSolvedForANameBeneathALine() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let lens = #"["eq",["div",1,"f"],["add",["div",1,"u"],["div",1,"v"]]]"#
        for (equation, name, root, condition) in [
            (#"["eq",["div","a","x"],3]"#, "x", #"["div","a",3]"#, #"[["ne","a",0]]"#),
            (#"["eq","R",["div","V","I"]]"#, "I", #"["div","V","R"]"#, #"[["ne","R",0],["ne","V",0]]"#),
            (
                lens, "f", #"["div",["mul","u","v"],["add","u","v"]]"#,
                #"[["ne","u",0],["ne","u",["mul",-1,"v"]],["ne","v",0]]"#
            ),
            (
                lens, "u", #"["div",["mul","f","v"],["add",["mul",-1,"f"],"v"]]"#,
                #"[["ne","f",0],["ne","f","v"],["ne","v",0]]"#
            ),
            (
                lens, "v", #"["div",["mul","f","u"],["add",["mul",-1,"f"],"u"]]"#,
                #"[["ne","f",0],["ne","f","u"],["ne","u",0]]"#
            ),
            // The name is divided by, and not the one solved for.
            (#"["eq",["div","x","a"],3]"#, "x", #"["mul",3,"a"]"#, #"[["ne","a",0]]"#),
            (#"["eq","R",["div","V","I"]]"#, "V", #"["mul","I","R"]"#, #"[["ne","I",0]]"#),
            (#"["eq",["pow","x",["div","a","a"]],"b"]"#, "x", #""b""#, #"[["ne","a",0]]"#),
        ] {
            let result = try await queue.submit(try Self.solve(equation, for: name), for: Self.owner).result.first
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            #expect(
                result == EngineResult(form, check: .symbolic, onlyWhere: try Self.condition(condition)),
                "\(equation) for \(name)")
        }
    }

    @Test func aRootThatIsOneOverANameIsOneWhereThatIsNotZero() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (equation, root) in [
            (#"["eq",["div",1,"x"],"a"]"#, #"["div",1,"a"]"#), (#"["eq",["mul","a","x"],3]"#, #"["div",3,"a"]"#),
        ] {
            let request = try Self.solve(equation, for: "x")
            let result = try await queue.submit(request, for: Self.owner).result
            let form = EngineResult.Form(try Self.structure(#"["eq","x",\#(root)]"#))
            let said = EngineResult(form, check: .symbolic, onlyWhere: try Self.condition(#"[["ne","a",0]]"#))
            #expect(result.cases.count == 2 && result.isWhole && result.first == said, "\(equation)")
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
        let result = try await queue.submit(try solve(equation, for: name), for: owner).result.first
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
        for (line, condition) in [
            (#"["div","r",12]"#, #"[["ne","P",0]]"#), (#"["div","r","m"]"#, #"[["ne","P",0],["ne","m",0]]"#),
        ] {
            let equation = #"["eq","A",["mul","P",["pow",["add",1,\#(line)],360]]]"#
            let found = try await Self.roots(equation, for: "r", in: queue)
            #expect(found.listed.count == 2 && found.remark == [.othersLeftOut], "\(line)")
            let result = try await queue.submit(try Self.solve(equation, for: "r"), for: Self.owner).result.first
            #expect(result.onlyWhere == (try Self.condition(condition)), "\(line)")
        }
    }

    @Test func aPowerThatIsToBeZeroHasOneRootThatIsConfirmed() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let line = #"["add",1,["div","r","m"]]"#
        for (equation, name, root, condition) in [
            (#"["eq",["pow",["add","x",["mul",-1,"a"]],2],0]"#, "x", #""a""#, nil as String?),
            (#"["eq",["pow",["add","x","b"],5],0]"#, "x", #"["mul",-1,"b"]"#, nil),
            // Where P is 0 every number is a root.
            (
                #"["eq",["mul","P",["pow",\#(line),12]],0]"#, "r", #"["mul",-1,"m"]"#,
                #"[["ne","m",0],["ne","P",0]]"#
            ),
        ] {
            let request = try Self.solve(equation, for: name)
            let result = try await queue.submit(request, for: Self.owner).result.first
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            let said = EngineResult(form, check: .symbolic, onlyWhere: try condition.map(Self.condition))
            #expect(result == said, "\(equation) for \(name)")
        }
    }

    @Test func aFormulaIsSolvedForANameUnderASquareRoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let swing = #"["eq","T",["mul",2,["constant","pi"],["sqrt",["div","L","g"]]]]"#
        let four = #"["mul",4,["pow",["constant","pi"],2]"#
        for (equation, name, root, condition) in [
            (#"["eq",["sqrt","x"],"a"]"#, "x", #"["pow","a",2]"#, #"[["ge","a",0]]"# as String?),
            (
                #"["eq","v",["sqrt",["mul",2,"g","h"]]]"#, "h", #"["div",["pow","v",2],["mul",2,"g"]]"#,
                #"[["ge","v",0],["ne","g",0]]"#
            ),
            (
                #"["eq","f",["div",1,["mul",2,["constant","pi"],["sqrt",["mul","L","C"]]]]]"#, "C",
                #"["div",1,\#(four),"L",["pow","f",2]]]"#, #"[["gt","f",0],["ne","L",0]]"#
            ),
            (
                swing, "L", #"["div",["mul",["pow","T",2],"g"],\#(four)]]"#, #"[["ge","T",0],["ne","g",0]]"#
            ),
            (swing, "g", #"["div",\#(four),"L"],["pow","T",2]]"#, #"[["gt","T",0],["ne","L",0]]"#),
            // a² is not below 0 at any real a.
            (#"["eq",["sqrt","x"],["pow","a",2]]"#, "x", #"["pow","a",4]"#, nil),
        ] {
            let request = try Self.solve(equation, for: name)
            let result = try await queue.submit(request, for: Self.owner).result.first
            let form = EngineResult.Form(try Self.structure(#"["eq","\#(name)",\#(root)]"#))
            let said = EngineResult(form, check: .symbolic, onlyWhere: try condition.map(Self.condition))
            #expect(result == said, "\(equation) for \(name)")
        }
        // c = √(a² + b²) has two roots.
        let both = try await queue.submit(
            try Self.solve(#"["eq","c",["sqrt",["add",["pow","a",2],["pow","b",2]]]]"#, for: "a"), for: Self.owner
        ).result.first
        guard case .operation(.list, let roots) = both.forms.first?.expression else {
            Issue.record("the roots are not a list")
            return
        }
        #expect(roots.count == 2)
        #expect(both.remark.isEmpty)
        #expect(both.onlyWhere == (try Self.condition(#"[["ge","c",0]]"#)))
    }

    @Test func aSquareRootThatIsToBeANumberIsSettledOnceForAll() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let settled = try Self.solve(#"["eq",["sqrt",["mul","a","x"]],3]"#, for: "x")
        let form = EngineResult.Form(try Self.structure(#"["eq","x",["div",9,"a"]]"#))
        #expect(
            try await queue.submit(settled, for: Self.owner).result.first
                == EngineResult(form, check: .symbolic, onlyWhere: try Self.condition(#"[["ne","a",0]]"#)))
        let none = try Self.solve(#"["eq",["sqrt",["mul","a","x"]],-3]"#, for: "x")
        #expect(try await queue.submit(none, for: Self.owner).result == EngineResult(.noSolution))
    }

    @Test func aNameUnderTwoRootsIsRefusedAndOneInsideAndOutsideARootIsSolved() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        await #expect(throws: EngineError.failed(.cannotSolve)) {
            let equation = #"["eq",["add",["sqrt","x"],["sqrt",["add","x","a"]]],"b"]"#
            return try await queue.submit(try Self.solve(equation, for: "x"), for: Self.owner).result
        }
        // √x = x − a has two solutions where a is not above 0.
        let result = try await queue.submit(
            try Self.solve(#"["eq",["sqrt","x"],["add","x",["mul",-1,"a"]]]"#, for: "x"), for: Self.owner
        ).result
        guard case .operation(.list, let roots) = result.forms.first?.expression else {
            Issue.record("the roots are not a list")
            return
        }
        #expect(roots.count == 2)
        #expect(result.onlyWhere == (try Self.condition(#"[["le","a",0]]"#)))
    }
}
