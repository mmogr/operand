import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation of which SymPy lists no solution, through the real
/// engine: that "no solution" is not said of one that has a solution.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct NoSolutionIsShownTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String) throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try structure(equation), arguments: [try structure(#""x""#)])
    }

    private static func roots(_ result: EngineResult) throws -> [Structure] {
        let first = try #require(result.forms.first)
        guard case .operation(.list, let roots) = first.expression else {
            Issue.record("the roots are not a list")
            return []
        }
        return roots
    }

    @Test func anEquationOfNumbersThatNoRouteAnswersHasItsSolutionsGiven() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let logarithm = #"["ln","x"]"#
        // (ln x + 1)⁷ = 2 has seven solutions, each exact, and e^(⁷√2 − 1) is the real one.
        let seven = try await queue.submit(
            try Self.solve(#"["eq",["pow",["add",\#(logarithm),1],7],2]"#), for: Self.owner
        ).result
        #expect(try Self.roots(seven).count == 7)
        #expect(seven.check == .symbolic)
        let real = try Self.structure(#"["eq","x",["exp",["add",-1,["root",2,7]]]]"#)
        #expect(try Self.roots(seven).first == real)
        // (ln x)⁹ + ln x = 1 has nine, none of which is written: each is a decimal.
        let nine = try await queue.submit(
            try Self.solve(#"["eq",["add",["pow",\#(logarithm),9],\#(logarithm)],1]"#), for: Self.owner
        ).result
        #expect(try Self.roots(nine).count == 9)
        #expect(nine.check == .numeric)
        // ln x + ln(x + 3) = ln 10 has 2 alone: −5 solves x(x + 3) = 10, and not this.
        let one = try await queue.submit(
            try Self.solve(#"["eq",["add",\#(logarithm),["ln",["add","x",3]]],["ln",10]]"#), for: Self.owner
        ).result
        #expect(one == EngineResult(EngineResult.Form(try Self.structure(#"["eq","x",2]"#)), check: .symbolic))
        // SymPy fails at cosh(ln x) = −10, which −10 ± √99 solve.
        let two = try await queue.submit(
            try Self.solve(#"["eq",["cosh",\#(logarithm)],-10]"#), for: Self.owner
        ).result
        #expect(try Self.roots(two).count == 2)
        #expect(two.check == .symbolic)
        // (∛x − 1)⁵ = 2 has three, as ∛x is 1 + ⁵√2 times a root of 1 at three of the five alone. Each is
        // written exactly, as the roots of x⁵ = 2 are.
        let three = try await queue.submit(
            try Self.solve(#"["eq",["pow",["add",["root","x",3],-1],5],2]"#), for: Self.owner
        ).result
        #expect(try Self.roots(three).count == 3)
        #expect(three.check == .symbolic)
    }

    /// e^(2u) + e^u = 6 with x³ + x for u comes to x³ + x = ln 2, whose real root is written by the formula
    /// for a cubic. e^(3x) − 3eˣ + ln 2 = 0 comes to a cubic in eˣ with ln 2 in it, whose three roots are real
    /// and are isolated: x is a decimal.
    @Test func aCubicAnEquationComesToHasItsRoots() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let cubic = #"["add",["pow","x",3],"x"]"#
        let exact = try await queue.submit(
            try Self.solve(
                #"["eq",["add",["pow",["constant","e"],["mul",2,\#(cubic)]],["pow",["constant","e"],\#(cubic)]],6]"#),
            for: Self.owner
        ).result
        let inner = #"["mul",2,["sqrt",["add",4,["mul",27,["pow",["ln",2],2]]]]]"#
        let under = #"["root",["add",["mul",6,["sqrt",3],["ln",2]],\#(inner)],3]"#
        let times = #"["mul",["pow",2,["div",2,3]],["sqrt",3]]"#
        let less = #"["div",["mul",-1,["pow",2,["div",2,3]],["sqrt",3]],["mul",3,\#(under)]]"#
        let root = try Self.structure(#"["eq","x",["add",\#(less),["div",\#(under),\#(times)]]]"#)
        #expect(exact == EngineResult(EngineResult.Form(root), check: .symbolic, remark: [.realSolutionsOnly]))
        // The three roots of t³ − 3t + ln 2 are real, and e to a power is two of them.
        let power = #"["pow",["constant","e"],"x"]"#
        let decimal = try await queue.submit(
            try Self.solve(#"["eq",["add",["pow",\#(power),3],["mul",-3,\#(power)],["ln",2]],0]"#), for: Self.owner
        ).result
        let digits = try Self.structure(
            #"["list",["eq","x",["decimal",-144648191888117629052674261945,29]],"#
                + #"["eq","x",["decimal",471448513904017313347010562920,30]]]"#)
        #expect(decimal.forms == [EngineResult.Form(digits, isApproximate: true)])
        #expect(decimal.check == .numeric)
    }

    @Test func anAbsoluteValueIsUndoneWhereverItStandsAndHoweverSmallItIs() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let size = #"["abs","x"]"#
        for (equation, solutions) in [
            (
                #"["eq",["add",["pow",["constant","e"],\#(size)],["pow",["constant","e"],"x"]],6]"#,
                #"["list",["eq","x",["ln",["add",3,["mul",-2,["sqrt",2]]]]],["eq","x",["ln",3]]]"#
            ),
            (
                #"["eq",\#(size),["div",1,["pow",10,30]]]"#,
                #"["list",["eq","x",["div",-1,1000000000000000000000000000000]],"#
                    + #"["eq","x",["div",1,1000000000000000000000000000000]]]"#
            ),
            (
                #"["eq",["abs",["erf","x"]],["div",1,2]]"#,
                #"["list",["eq","x",["decimal",-476936276204469873381418353643,30]],"#
                    + #"["eq","x",["decimal",476936276204469873381418353643,30]]]"#
            ),
        ] {
            let found = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            let isApproximate = found.check == .numeric
            #expect(found.forms == [EngineResult.Form(try Self.structure(solutions), isApproximate: isApproximate)])
            #expect(found.remark == [.realSolutionsOnly])
        }
    }

    @Test func noSolutionIsSaidWhereTheSidesDifferByANameThatIsNotZero() async throws {
        // Every number solves |2x| − 2|x| = b and x − x = b where b is 0. Of b² + 1 no value is.
        let queue = EngineQueue(EngineContractTests.engine)
        let sizes = #"["add",["abs",["mul",2,"x"]],["mul",-2,["abs","x"]]]"#
        for equation in [#"["eq",\#(sizes),"b"]"#, #"["eq",["add","x",["mul",-1,"x"]],"b"]"#] {
            let result = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(result.cases.count == 2 && result.isWhole, "\(equation)")
            #expect(result.first.onlyWhere == (try Self.condition(#"[["ne","b",0]]"#)), "\(equation)")
        }
        let none = try Self.solve(#"["eq",\#(sizes),["add",["pow","b",2],1]]"#)
        #expect(try await queue.submit(none, for: Self.owner).result == EngineResult(.noSolution))
    }

    /// What is said of the names, from its encoded form.
    private static func condition(_ encoded: String) throws -> EngineResult.Condition {
        try EngineResult.Condition.decode(in: Array(encoded.utf8), at: 0, .before).condition
    }

    @Test func anEquationWithOtherNamesThatNoRouteAnswersHasItsSolutionsGiven() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let power = #"["pow",["constant","e"],"x"]"#
        // A = P·e^(r·x) gives ln(A/P)/r, which is no real number where A/P is below 0.
        let growth = try await queue.submit(
            try Self.solve(#"["eq","A",["mul","P",["pow",["constant","e"],["mul","r","x"]]]]"#), for: Self.owner
        ).result.first
        let formula = try Self.structure(#"["eq","x",["div",["ln",["div","A","P"]],"r"]]"#)
        #expect(
            growth
                == EngineResult(
                    EngineResult.Form(formula), check: .symbolic, remark: [.realSolutionsOnly],
                    onlyWhere: try Self.condition(#"[["gt",["div","A","P"],0],["ne","r",0]]"#)))
        // √(eˣ + a) = b has no solution where b is below 0, nor a real one where b² is not past a.
        let root = try await queue.submit(
            try Self.solve(#"["eq",["sqrt",["add",\#(power),"a"]],"b"]"#), for: Self.owner
        ).result.first
        #expect(root.remark == [.realSolutionsOnly])
        let above = #"["gt",["add",["mul",-1,"a"],["pow","b",2]],0]"#
        #expect(root.onlyWhere == (try Self.condition(#"[["ge","b",0],\#(above)]"#)))
        // eˣ = −a² − 1 has no real solution whatever a is.
        let none = try Self.solve(#"["eq",\#(power),["add",["mul",-1,["pow","a",2]],-1]]"#)
        #expect(try await queue.submit(none, for: Self.owner).result == EngineResult(.noRealSolution))
        // 0 has a value where b is 0, and there every number solves e^(b·x) = 1.
        let every = try await queue.submit(
            try Self.solve(#"["eq",["pow",["constant","e"],["mul","b","x"]],1]"#), for: Self.owner
        ).result.first
        #expect(every.forms.first?.expression == (try Self.structure(#"["eq","x",0]"#)))
        #expect(every.onlyWhere == (try Self.condition(#"[["ne","b",0]]"#)))
    }

    @Test func noSolutionIsNotSaidOfAnEquationThatHasOne() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let logarithm = #"["ln","x"]"#
        // The seventh roots of c are not all real, and ln x is then to be what is not shown to be real.
        await #expect(throws: EngineError.failed(.cannotSolve)) {
            let equation = #"["eq",["pow",["add",\#(logarithm),"b"],7],"c"]"#
            return try await queue.submit(try Self.solve(equation), for: Self.owner).result
        }
        // SymPy lists no solution of (ln x)⁵ + ln x = π, and two of the seven of (ln x)⁷ − (ln x)² = 1.
        for (equation, count) in [
            (#"["eq",["add",["pow",\#(logarithm),5],\#(logarithm)],["constant","pi"]]"#, 5),
            (#"["eq",["add",["pow",\#(logarithm),7],["mul",-1,["pow",\#(logarithm),2]]],1]"#, 7),
        ] {
            let found = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(found.check == .numeric)
            guard case .operation(.list, let solutions)? = found.forms.first?.expression else {
                Issue.record("no list: \(equation)")
                continue
            }
            #expect(solutions.count == count, "\(equation)")
        }
        for equation in [
            #"["eq",["add",\#(logarithm),1],\#(logarithm)]"#,
            #"["eq",["pow",["constant","e"],"x"],0]"#,
            #"["eq",\#(logarithm),["ln",["add","x",1]]]"#,
            #"["eq",["sec","x"],0]"#,
        ] {
            let result = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(result == EngineResult(.noSolution), "\(equation)")
        }
    }
}
