import EngineInterface
import ExpressionCore
import Operations
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// Where an answer holds, beneath it on screen and after it to VoiceOver.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct ConditionViewTests {
    /// A line that shows `form` as its answer.
    private static func state(
        _ form: String, onlyWhere condition: String?, remark: EngineResult.Remark = []
    ) throws -> LineState {
        let held = try condition.map { try EngineResult.Condition.decode(in: Array($0.utf8), at: 0).condition }
        let result = EngineResult(
            .init(try SessionTests.structure(form)), check: .symbolic, remark: remark, onlyWhere: held)
        let request = EngineRequest(
            operation: .solve, expression: try SessionTests.structure(#""x""#), arguments: [])
        return .answered(.result(result), for: request)
    }

    private static func view(_ state: LineState) throws -> AnswerView {
        AnswerView(
            form: state.forms.first, sentence: nil, remark: state.remark, condition: state.condition,
            pointSize: 27
        ) {}
    }

    private static func height(_ state: LineState, width: Double) throws -> Int {
        try #require(ImageRenderer(content: try view(state).frame(width: width)).cgImage).height
    }

    /// The answers to `A = P(1 + r)ᵗ` for t, and to `|x − a| = b` and `sin⁻¹ x = a`
    /// for x.
    nonisolated private static let three = [
        (
            #"["eq","t",["div",["ln",["div","A","P"]],["ln",["add",1,"r"]]]]"#,
            #"[["gt",["div","A","P"],0],["gt",["add",1,"r"],0]]"#,
            "Only where A over P is greater than 0 and 1 plus r is greater than 0."
        ),
        (
            #"["list",["eq","x",["add","a","b"]],["eq","x",["add","a",["mul",-1,"b"]]]]"#, #"[["ge","b",0]]"#,
            "Only where b is greater than or equal to 0."
        ),
        (
            #"["eq","x",["sin","a"]]"#,
            #"[["le",["le",["div",["mul",-1,["constant","pi"]],2],"a"],["div",["constant","pi"],2]]]"#,
            "Only where negative pi over 2 is less than or equal to a is less than or equal to pi over 2."
        ),
    ]

    @Test(arguments: three)
    func whereAnAnswerHoldsIsBeneathItAndReadAfterItAndBeforeWhatElseIsSaid(
        form: String, condition: String, said: String
    ) throws {
        let plain = try Self.state(form, onlyWhere: nil)
        let answer = AnswerView.spoken(try #require(plain.forms.first))
        #expect(!answer.hasSuffix("."))
        for (remark, end) in [
            ([], ""), ([.realSolutionsOnly], " Only the real solutions are listed. There may be complex ones."),
        ] as [(EngineResult.Remark, String)] {
            let state = try Self.state(form, onlyWhere: condition, remark: remark)
            let read = AnswerView.spoken(
                try #require(state.forms.first), remark: state.remark, condition: state.condition)
            #expect(read == "\(answer). \(said)\(end)")
            let without = try Self.height(Self.state(form, onlyWhere: nil, remark: remark), width: 360)
            #expect(try Self.height(state, width: 360) > without)
        }
    }

    @Test func theNamesAnAnswerTurnsOnAreInOneSentenceAfterIt() throws {
        let state = try Self.state(#"["eq","x","a"]"#, onlyWhere: #"["a","b"]"#)
        #expect(
            AnswerView.spoken(try #require(state.forms.first), condition: state.condition)
                == "x equals a. This holds only for some values of a and b.")
        // Before every number but those listed the remark comes first.
        let except = try Self.state(#"["eq","x",0]"#, onlyWhere: #"["a"]"#, remark: [.everyNumberExcept])
        #expect(
            AnswerView.spoken(try #require(except.forms.first), remark: except.remark, condition: except.condition)
                == "Every number except x equals 0. This holds only for some values of a.")
    }

    /// Two statements on one row, on two where the row is narrower, and one that is
    /// wider than the row on one of its own.
    @Test func aRowBreaksBetweenStatementsAndNeverInOne() throws {
        let two = try Self.state(Self.three[0].0, onlyWhere: Self.three[0].1)
        let (wide, narrow) = (try Self.height(two, width: 360), try Self.height(two, width: 180))
        #expect(narrow > wide && narrow < wide + 40)
        let chain = try Self.state(Self.three[2].0, onlyWhere: Self.three[2].1)
        let (whole, cut) = (try Self.height(chain, width: 360), try Self.height(chain, width: 100))
        #expect(cut > whole && cut < whole + 40)
    }

    /// The height drawn of parts 10 high, in rows 4 apart, with 5 between two parts.
    @Test func whatDoesNotFitInARowIsOnTheNextAndEachRowEndsAtTheRight() throws {
        func drawn(_ widths: [Double], in width: Double) throws -> CGImage {
            let row = WrappedRow(gap: 5, spacing: 4) {
                ForEach(widths.indices, id: \.self) { Color.red.frame(width: widths[$0], height: 10) }
            }
            return try #require(
                ImageRenderer(content: row.frame(width: width, alignment: .trailing).background(.blue)).cgImage)
        }
        #expect(try drawn([40, 40], in: 85).height == 10 && drawn([40, 40], in: 84).height == 24)
        #expect(try drawn([40, 40, 40], in: 84).height == 38)
        let image = try drawn([80, 40], in: 100)
        #expect(try ScreenLayoutTests.pane(in: image, across: 99, down: 20) == "lines")
        #expect(try ScreenLayoutTests.pane(in: image, across: 50, down: 20) == "graph")
        #expect(try ScreenLayoutTests.pane(in: image, across: 10, down: 5) == "graph")
    }

    /// The maths is amber on every line, and the words white; the sentence of the
    /// names is neither.
    @Test func theStatementsAreInAmber() async throws {
        let statement = try #require(try Self.state(#"["eq","x",0]"#, onlyWhere: #"[["ge","b",0]]"#).condition)
        #expect(try await LineGroundTests.inks(of: ConditionView(condition: statement)) == [true, true])
        let names = try #require(try Self.state(#"["eq","x",0]"#, onlyWhere: #"["b"]"#).condition)
        #expect(try await LineGroundTests.inks(of: ConditionView(condition: names)) == [false, false])
    }

    @Test func aLineSolvedSaysWhereItsAnswerHoldsAndATapToItsDecimalsKeepsThat() async throws {
        let keys = ["x", "power", "2", "next slot", "equals", "a"]
        let meaning = try LineTests.typed(keys).tree.read()
        let name = try SessionTests.structure(#""x""#)
        let solve = EngineRequest(operation: .solve, expression: meaning, arguments: [name])
        let form = EngineResult.Form(try SessionTests.structure(#"["eq","x",["mul",["sqrt",2],"a"]]"#))
        let other = EngineResult.Form(
            try SessionTests.structure(#"["eq","x",["mul",["decimal",15,1],"a"]]"#), isApproximate: true)
        let condition = try EngineResult.Condition.decode(in: Array(#"[["ne","a",0]]"#.utf8), at: 0).condition
        let engine = ScriptedEngine(
            script: [solve: .result(EngineResult(form, check: .symbolic, onlyWhere: condition))],
            forms: [
                FormsRequest(form.expression): .result(EngineResult(form, otherForms: [other], check: .unchecked))
            ])
        let session = try SessionTests.typed(keys, over: engine)
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        let end = " Only where a is not equal to 0."
        #expect(session.said(of: session.lines[1])?.hasSuffix(end) == true)
        session.turn(session.lines[1])
        await session.settle()
        #expect(session.said(of: session.lines[1])?.contains("approximately") == true)
        #expect(session.said(of: session.lines[1])?.hasSuffix(end) == true)
    }
}
