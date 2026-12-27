import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// Solutions are shown exact and then with their decimals, each marked for
/// itself: a rounded one with ≈, and one that is as it was with =.
struct SolutionFormsTests {
    private static let request = EngineRequest(
        operation: .solve, expression: .name(Name("x")!), arguments: [.name(Name("x")!)])
    private static let rootTwo = #"["decimal",141421356237309504880168872421,29]"#

    private static func structure(_ values: [String]) throws -> Structure {
        let items = values.map { #"["eq","x",\#($0)]"# }
        return try Typed.structure(items.count == 1 ? items[0] : #"["list",\#(items.joined(separator: ","))]"#)
    }

    private static func exact(_ value: String) throws -> AnswerForm.Solution {
        .exact(try Typed.tree(#"["eq","x",\#(value)]"#))
    }

    private static func rounded(_ value: String) throws -> AnswerForm.Solution {
        .rounded(try Typed.tree(#""x""#), try Typed.tree(value))
    }

    /// How solutions the engine marks approximate are shown.
    private static func shown(_ values: String...) throws -> AnswerForm? {
        let form = EngineResult.Form(try structure(values), isApproximate: true)
        let forms = EngineResult(form, check: .symbolic).answerForms()
        return forms.count == 1 ? forms[0] : nil
    }

    private static func solutions(_ solutions: AnswerForm.Solution...) -> AnswerForm {
        AnswerForm(content: .solutions(solutions), isApproximate: true)
    }

    @Test func onlyASolutionThatHoldsADecimalIsMarkedRounded() throws {
        let mixed = Self.solutions(
            try Self.exact("2"), try Self.rounded(#"["decimal",1414213562,9]"#), try Self.exact(#""a""#),
            try Self.exact(#"["div",1,2]"#))
        #expect(try Self.shown("2", Self.rootTwo, #""a""#, #"["div",1,2]"#) == mixed)
        let alone = Self.solutions(try Self.rounded(#"["decimal",1414213562,9]"#))
        #expect(try Self.shown(Self.rootTwo) == alone)
    }

    /// 2 + √2/10³⁰ is 2 to every digit sent, and is still marked rounded
    /// beside a 2 that is not.
    @Test func aSolutionThatRoundsToAWholeNumberIsStillMarkedRounded() throws {
        let both = Self.solutions(try Self.exact("2"), try Self.rounded("2"))
        #expect(try Self.shown("2", #"["decimal",200000000000000000000000000000,29]"#) == both)
    }

    @Test func aHugeATinyAndAComplexSolutionAreShownToTheDigitsADecimalHas() throws {
        let shown = try Self.shown(
            #"["decimal",14142135623730950488016887242100000000000,0]"#,
            #"["decimal",-141421356237309504880168872421,69]"#, #"["mul",\#(Self.rootTwo),["constant","i"]]"#)
        let expected = Self.solutions(
            try Self.rounded(#"["mul",["decimal",1414213562,9],["pow",10,40]]"#),
            try Self.rounded(#"["mul",["decimal",-1414213562,9],["pow",10,-40]]"#),
            try Self.rounded(#"["mul",["decimal",1414213562,9],["constant","i"]]"#))
        #expect(shown == expected)
        // √2·10⁴⁰·i has no digit past those it is shown to.
        let huge = Self.solutions(
            try Self.rounded(#"["mul",["decimal",1414213562,9],["pow",10,40],["constant","i"]]"#))
        #expect(
            try Self.shown(#"["mul",["decimal",14142135623730950488016887242100000000000,0],["constant","i"]]"#) == huge
        )
    }

    /// The engine lists what is left out of every number, and rounds nothing
    /// of it; nor has a solve that was cancelled anything to ask of.
    @Test func whatIsLeftOutOfEveryNumberAndACancelledSolveAskForNoDecimals() throws {
        let form = EngineResult.Form(try Self.structure([#"["sqrt",2]"#]))
        for (remark, asks) in [
            ([] as EngineResult.Remark, true), ([.realSolutionsOnly], true), ([.everyNumberExcept], false),
        ] {
            let result = EngineResult(form, check: .symbolic, remark: remark)
            let state = LineState.answered(.result(result), for: Self.request)
            #expect((state.formsToAsk == FormsRequest(form.expression)) == asks)
            #expect((state.formsToAsk == nil) == !asks)
        }
        #expect(LineState.stopped(Self.request).formsToAsk == nil)
    }

    /// Two answers saved before solutions had decimals: the roots of
    /// x² = 2, exact and alone, and those of x³ − 3x + 1 = 0, which came as
    /// decimals. Each reads as it was, is saved again byte for byte, and the
    /// first asks for its decimals.
    @Test func solutionsSavedBeforeTheyHadDecimalsOpenAsTheyWere() throws {
        let answers = [
            (
                #"["eq",["pow","x",2],2]"#,
                #""forms":[{"expression":["list",["eq","x",["mul",-1,["sqrt",2]]],["eq","x",["sqrt",2]]],"#
                    + #""approximate":false}],"checked":"symbolically"}"#
            ),
            (
                #"["eq",["add",["pow","x",3],["mul",-3,"x"],1],0]"#,
                #""forms":[{"expression":["list",["eq","x",["decimal",-187938524157181676810821855465,29]],"#
                    + #"["eq","x",["decimal",347296355333860697703433253539,30]],"#
                    + #"["eq","x",["decimal",153208888623795607040478530111,29]]],"#
                    + #""approximate":true}],"checked":"numerically"}"#
            ),
        ]
        let lines = try answers.enumerated().map { index, answer in
            let tree = SavedExample.text(try Typed.tree(answer.0).encoded)
            let source = index * 2 + 2
            return #"{"id":\#(source),"tree":\#(tree)},{"id":\#(source + 1),"tree":\#(tree),"#
                + #""origin":{"operation":"solve","arguments":["x"],"source":\#(source)},"#
                + #""answer":{"asked":\#(answer.0),\#(answer.1)}"#
        }
        let saved =
            #"{"version":4,"next":6,"sections":[{"id":1,"title":"","lines":["#
            + lines.joined(separator: ",") + "]}]}"
        let read = try Worksheet(saved: SavedExample.bytes(saved))
        #expect(SavedExample.text(try read.saved()) == saved)
        #expect(read.lines[1].state.forms.map(\.isApproximate) == [false])
        #expect(read.lines[1].state.formsToAsk != nil)
        let decimals = Self.solutions(
            try Self.rounded(#"["decimal",-1879385242,9]"#), try Self.rounded(#"["decimal",3472963553,10]"#),
            try Self.rounded(#"["decimal",1532088886,9]"#))
        #expect(read.lines[3].state.forms.count == 1 && read.lines[3].state.forms.first == decimals)
        #expect(read.lines[3].state.formsToAsk == nil)
    }

    /// The answer to x⁵ + x = 2 saved when its root 1 was given as a decimal:
    /// the digits do not say that it is exact.
    @Test func aRationalRootSavedAsADecimalIsShownRounded() throws {
        let one = #"["decimal",100000000000000000000000000000,29]"#
        let equation = #"["eq",["add",["pow","x",5],"x"],2]"#
        let tree = SavedExample.text(try Typed.tree(equation).encoded)
        let saved =
            #"{"version":4,"next":4,"sections":[{"id":1,"title":"","lines":[{"id":2,"tree":\#(tree)},"#
            + #"{"id":3,"tree":\#(tree),"origin":{"operation":"solve","arguments":["x"],"source":2},"#
            + #""answer":{"asked":\#(equation),"forms":[{"expression":["eq","x",\#(one)],"approximate":true}],"#
            + #""checked":"numerically"}}]}]}"#
        let read = try Worksheet(saved: SavedExample.bytes(saved))
        #expect(SavedExample.text(try read.saved()) == saved)
        #expect(read.lines[1].state.forms.first == Self.solutions(try Self.rounded("1")))
        // Solved again it is exact, beside a root that is not.
        let again = Self.solutions(try Self.exact("1"), try Self.rounded(#"["decimal",1414213562,9]"#))
        #expect(try Self.shown("1", Self.rootTwo) == again)
    }

    /// Solutions with their decimals are saved in the version they were
    /// before, and read back so.
    @Test func solutionsWithTheirDecimalsAreSavedInTheVersionTheyWere() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#)
        let request = EngineRequest(
            operation: .simplify, expression: try Typed.structure(#"["sqrt",8]"#), arguments: [])
        let result = EngineResult(
            EngineResult.Form(try Self.structure(["2", #"["sqrt",2]"#])),
            otherForms: [EngineResult.Form(try Self.structure(["2", Self.rootTwo]), isApproximate: true)],
            check: .symbolic)
        let worksheet = typed.answering(typed.lines[0].id, request, with: .result(result))
        let saved = try worksheet.saved()
        #expect(SavedExample.text(saved).hasPrefix(#"{"version":4,"#))
        #expect(try Worksheet(saved: saved).lines[0].state == worksheet.lines[0].state)
    }
}
