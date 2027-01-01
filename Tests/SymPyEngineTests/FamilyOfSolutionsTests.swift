import EngineInterface
import ExpressionCore
import Testing

/// An equation whose real solutions have no end gives them, through the
/// real engine, as families: each an offset plus a step times the constant
/// for any whole number, with what the result says beside it.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct FamilyOfSolutionsTests {
    private static let owner = RequestOwner(1)
    private static let wholeNumber = #"["constant","whole-number"]"#
    private static let piTimesK = #"["mul",\#(wholeNumber),["constant","pi"]]"#
    private static let twoPiTimesK = #"["mul",2,\#(wholeNumber),["constant","pi"]]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String) throws -> EngineRequest {
        EngineRequest(operation: .solve, expression: try structure(equation), arguments: [try structure(#""x""#)])
    }

    private static func result(
        _ form: String, _ remark: EngineResult.Remark, check: EngineResult.Check = .symbolic
    ) throws -> EngineResult {
        EngineResult(EngineResult.Form(try structure(form)), check: check, remark: remark)
    }

    @Test func anEquationWhoseRealSolutionsHaveNoEndGivesThemAsFamilies() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let sixth = #"["add",["div",["constant","pi"],6],\#(Self.twoPiTimesK)]"#
        let fiveSixths = #"["add",["div",["mul",5,["constant","pi"]],6],\#(Self.twoPiTimesK)]"#
        let degrees =
            #"["list",["eq","x",["add",30,["mul",360,\#(Self.wholeNumber)]]],"#
            + #"["eq","x",["add",150,["mul",360,\#(Self.wholeNumber)]]]]"#
        for (equation, form) in [
            (#"["eq",["sin","x"],0]"#, #"["eq","x",\#(Self.piTimesK)]"#),
            (#"["eq",["cos","x"],0]"#, #"["eq","x",["add",["div",["constant","pi"],2],\#(Self.piTimesK)]]"#),
            (#"["eq",["sin","x"],["div",1,2]]"#, #"["list",["eq","x",\#(sixth)],["eq","x",\#(fiveSixths)]]"#),
            (#"["eq",["tan","x"],1]"#, #"["eq","x",["add",["div",["constant","pi"],4],\#(Self.piTimesK)]]"#),
            (#"["eq",["sin",["mul",2,"x"]],0]"#, #"["eq","x",["div",\#(Self.piTimesK),2]]"#),
            (#"["eq",["mul",2,["sin","x"],["cos","x"]],0]"#, #"["eq","x",["div",\#(Self.piTimesK),2]]"#),
            (#"["eq",["sin",["degrees","x"]],["div",1,2]]"#, degrees),
            (#"["eq",["pow",["sin","x"],2],1]"#, #"["eq","x",["add",["div",["constant","pi"],2],\#(Self.piTimesK)]]"#),
            // 0 is the member at k = 0, and 1 is a root of no family.
            (#"["eq",["mul","x",["sin","x"]],0]"#, #"["eq","x",\#(Self.piTimesK)]"#),
            (#"["eq",["mul",["add","x",-1],["sin","x"]],0]"#, #"["list",["eq","x",1],["eq","x",\#(Self.piTimesK)]]"#),
        ] {
            let found = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(found == (try Self.result(form, [.anyWholeNumber])), "\(equation)")
        }
    }

    @Test func aFamilySaysWhenAMemberIsLeftOutAndWhenOnlyTheRealSolutionsAreListed() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        // As typed, sin x / x has no value at 0.
        let quotient = try await queue.submit(try Self.solve(#"["eq",["div",["sin","x"],"x"],0]"#), for: Self.owner)
            .result
        let butZero = try Self.result(#"["eq","x",\#(Self.piTimesK)]"#, [.anyWholeNumberButZero], check: .numeric)
        #expect(quotient == butZero)
        // sin x = cos x is not shown to have no solution off the real line.
        let equal = try await queue.submit(try Self.solve(#"["eq",["sin","x"],["cos","x"]]"#), for: Self.owner).result
        let quarter = #"["eq","x",["add",["div",["constant","pi"],4],\#(Self.piTimesK)]]"#
        #expect(equal == (try Self.result(quarter, [.anyWholeNumber, .realSolutionsOnly])))
        // SymPy writes π/8 as atan(√(2 − √2)/√(2 + √2)); once shown to be π/8 it is written so.
        let triple = try await queue.submit(
            try Self.solve(#"["eq",["sin",["mul",3,"x"]],["cos","x"]]"#), for: Self.owner
        ).result
        let eighths =
            #"["list",["eq","x",["add",["div",["constant","pi"],8],["div",\#(Self.piTimesK),2]]],"#
            + #"["eq","x",["add",["div",["constant","pi"],4],\#(Self.piTimesK)]]]"#
        #expect(triple == (try Self.result(eighths, [.anyWholeNumber, .realSolutionsOnly], check: .numeric)))
        for equation in [
            #"["eq",["sin",["mul","a","x"]],0]"#, #"["eq",["sin","x"],["div","x",10]]"#,
            #"["eq",["div",["sin","x"],["tan","x"]],0]"#, #"["eq",["div",["sin","x"],["sin","x"]],1]"#,
        ] {
            await #expect(throws: EngineError.failed(.cannotSolve), "\(equation)") {
                try await queue.submit(try Self.solve(equation), for: Self.owner).result
            }
        }
    }

    @Test func aFamilyHasNoOtherFormAndAnEquationSolvedOverTheRealNumbersIsAnsweredAsItWas() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let family = try Self.structure(#"["eq","x",["add",["div",["constant","pi"],6],\#(Self.twoPiTimesK)]]"#)
        let given = EngineResult(EngineResult.Form(family), check: .unchecked, remark: [.anyWholeNumber])
        guard case .forms(let held, _, _) = given.cases[0].content else { return }
        #expect(try await queue.submit(FormsRequest(held[0].expression), for: Self.owner).result == given)
        for (equation, root) in [(#"["eq",["pow",2,"x"],8]"#, "3"), (#"["eq",["pow",["constant","e"],"x"],1]"#, "0")] {
            let found = try await queue.submit(try Self.solve(equation), for: Self.owner).result
            #expect(found == (try Self.result(#"["eq","x",\#(root)]"#, [.realSolutionsOnly])), "\(equation)")
        }
    }
}
