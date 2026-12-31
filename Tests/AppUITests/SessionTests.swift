import EngineInterface
import ExpressionCore
import Operations
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// With a selection the line offers the operations that apply to
/// it, a tap on one adds a line beneath holding the engine's result, and a
/// tap on a result turns it to its next form; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionTests {
    /// The structure `expression` spells in its encoded form.
    static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    /// A session over `engine`, with the keys named pressed in turn.
    static func typed(_ names: [String], over engine: any Engine = ScriptedEngine()) throws -> Session {
        let session = Session(engine: engine)
        for name in names { session.press(try LineTests.key(name)) }
        return session
    }

    /// `x² − 1`, key by key.
    static let squareLessOne = ["x", "power", "2", "next slot", "minus", "1"]

    /// Selects the whole of the edited line.
    static func selectAll(_ session: Session) throws {
        session.tap(session.editing, at: session.editor.cursor)
        session.select(try #require(session.editor.path.last))
    }

    @Test func selectingXSquaredLessOneAndTappingFactorShowsItsFactorsOnTheNextLine() async throws {
        let meaning = try LineTests.typed(Self.squareLessOne).tree.read()
        let factors = try Self.structure(#"["mul",["add","x",-1],["add","x",1]]"#)
        let factor = EngineRequest(operation: .factor, expression: meaning, arguments: [])
        let result = EngineResult(EngineResult.Form(factors), check: .unchecked)
        let engine = ScriptedEngine(script: [factor: .result(result)])
        let session = try Self.typed(Self.squareLessOne, over: engine)
        try Self.selectAll(session)
        #expect(
            session.offers.map(\.badge) == [
                "Simplify", "Expand", "Factor", "Differentiate by x", "Integrate by x", "Series in x",
                "Substitute for x",
            ])
        let typed = session.lines[0]
        session.run(try #require(session.offers.first { $0.badge == "Factor" }))
        await session.settle()
        #expect(session.lines.count == 2)
        #expect(session.lines[0].id == typed.id && session.lines[0].expression == typed.expression)
        let made = session.lines[1]
        #expect(made.origin == Origin(operation: .factor, arguments: [], source: typed.id))
        guard case .maths(let tree) = session.shown.form(of: made)?.content else {
            Issue.record("the line beneath shows no maths")
            return
        }
        #expect(try tree.read() == factors)
        #expect(tree.spokenForm() == "open bracket x minus 1 close bracket open bracket x plus 1 close bracket")
        #expect(await engine.events.contains(.ended(factor)))
    }

    @Test func nothingSelectedOffersNoBadgeAndABadgeTapsOnlyWithASelection() async throws {
        let session = try Self.typed(Self.squareLessOne)
        #expect(session.offers.isEmpty)
        try Self.selectAll(session)
        let offer = try #require(session.offers.first)
        session.tap(session.editing, at: session.editor.cursor)
        session.tap(session.editing, at: Cursor(slot: .root, offset: 0))
        #expect(session.offers.isEmpty)
        session.run(offer)
        await session.settle()
        #expect(session.lines.count == 1)
    }

    @Test func aTapOnAThirdTurnsItToItsApproximateDecimalAndBack() async throws {
        let session = try Self.typed(["fraction", "1", "next slot", "3"])
        await session.settle()
        let line = session.lines[0]
        var shown: [AnswerForm?] = []
        for _ in 0..<3 {
            shown.append(session.shown.form(of: line))
            session.turn(line)
        }
        #expect(
            shown.map { $0?.content } == [
                .maths(try Self.tree(#"["div",1,3]"#)), .text("0.3333333333"),
                .maths(
                    try Self.tree(#"["div",1,3]"#)),
            ])
        #expect(shown.map { $0.flatMap(AnswerView.mark) } == [nil, "≈", nil])
    }

    @Test func aQuartersDecimalIsExactAndDrawnWithNoMark() async throws {
        let session = try Self.typed(["fraction", "1", "next slot", "4"])
        await session.settle()
        session.turn(session.lines[0])
        let decimal = try #require(session.shown.form(of: session.lines[0]))
        #expect(decimal.content == .text("0.25") && AnswerView.mark(decimal) == nil)
        #expect(AnswerView.spoken(decimal) == "0.25")
        #expect(
            AnswerView.spoken(AnswerForm(content: .text("0.3333333333"), isApproximate: true))
                == "approximately 0.3333333333")
    }

    @Test func solvingXSquaredEqualsFourShowsBothRootsAsAList() async throws {
        let keys = ["x", "power", "2", "next slot", "equals", "4"]
        let meaning = try LineTests.typed(keys).tree.read()
        let solve = EngineRequest(operation: .solve, expression: meaning, arguments: [try Self.structure(#""x""#)])
        let roots = try Self.structure(#"["list",["eq","x",-2],["eq","x",2]]"#)
        let engine = ScriptedEngine(script: [solve: .result(EngineResult(EngineResult.Form(roots), check: .symbolic))])
        let session = try Self.typed(keys, over: engine)
        try Self.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        let form = try #require(session.shown.form(of: session.lines[1]))
        #expect(form.content == .list([try Self.tree(#"["eq","x",-2]"#), try Self.tree(#"["eq","x",2]"#)]))
        #expect(AnswerView.spoken(form) == "x equals negative 2, x equals 2")
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }

    @Test func aListOfTheRealSolutionsOnlySaysSoOnScreenAndToVoiceOver() async throws {
        let keys = ["2", "power", "x", "next slot", "equals", "8"]
        let meaning = try LineTests.typed(keys).tree.read()
        let solve = EngineRequest(operation: .solve, expression: meaning, arguments: [try Self.structure(#""x""#)])
        let root = EngineResult.Form(try Self.structure(#"["eq","x",3]"#))
        let engine = ScriptedEngine(
            script: [solve: .result(EngineResult(root, check: .symbolic, remark: [.realSolutionsOnly]))])
        let session = try Self.typed(keys, over: engine)
        try Self.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        let line = session.lines[1]
        #expect(line.state.remark == [.realSolutionsOnly])
        #expect(session.lines[0].state.remark.isEmpty)
        let form = try #require(session.shown.form(of: line))
        #expect(
            AnswerView.spoken(form, remark: line.state.remark)
                == "x equals 3. Only the real solutions are listed. There may be complex ones.")
        let plain = AnswerView(form: form, sentence: nil, pointSize: 20) {}
        let remarked = AnswerView(form: form, sentence: nil, remark: line.state.remark, pointSize: 20) {}
        let heights = [
            ImageRenderer(content: plain).cgImage?.height, ImageRenderer(content: remarked).cgImage?.height,
        ].compactMap(\.self)
        #expect(heights.count == 2 && heights[0] < heights[1])
    }

    @Test(
        arguments: [
            (
                [.notWhereItDividesByZero],
                "A value that makes the equation divide by 0 is not a solution."
            ),
            ([.notWhereARootIsNegative], "A value that needs a square root to be negative is not a solution."),
            (
                [.notWhereItDividesByZero, .notWhereARootIsNegative],
                "A value that makes the equation divide by 0, or needs a square root to be negative, is not a solution."
            ),
            ([.othersLeftOut], "There are other solutions, which are not listed."),
            (
                [.othersLeftOut, .notWhereItDividesByZero],
                "There are other solutions, which are not listed. "
                    + "A value that makes the equation divide by 0 is not a solution."
            ),
        ] as [(EngineResult.Remark, String)])
    func whatIsSaidOfTheOtherNamesIsBeneathTheSolutionsAndReadAfterThem(
        remark: EngineResult.Remark, said: String
    ) throws {
        let root = EngineResult.Form(try Self.structure(#"["eq","x",["mul",3,"a"]]"#))
        let result = EngineResult(root, check: .symbolic, remark: remark)
        let form = try #require(result.answerForms().first)
        #expect(AnswerView.spoken(form, remark: result.remark) == "x equals 3 a. \(said)")
        let heights = [[], result.remark].compactMap { remark in
            ImageRenderer(content: AnswerView(form: form, sentence: nil, remark: remark, pointSize: 20) {})
                .cgImage?.height
        }
        #expect(heights.count == 2 && heights[0] < heights[1])
    }

    @Test func theNumbersAnEquationLeavesOutAreNamedInOneSentenceOnScreenAndToVoiceOver() async throws {
        let keys = ["fraction", "x", "next slot", "x", "next slot", "equals", "1"]
        let meaning = try LineTests.typed(keys).tree.read()
        let solve = EngineRequest(operation: .solve, expression: meaning, arguments: [try Self.structure(#""x""#)])
        let zero = EngineResult.Form(try Self.structure(#"["eq","x",0]"#))
        let engine = ScriptedEngine(
            script: [solve: .result(EngineResult(zero, check: .symbolic, remark: [.everyNumberExcept]))])
        let session = try Self.typed(keys, over: engine)
        try Self.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        let line = session.lines[1]
        let form = try #require(session.shown.form(of: line))
        #expect(AnswerView.spoken(form, remark: line.state.remark) == "Every number except x equals 0.")
        let trees = try [#"["eq","x",-1]"#, #"["eq","x",0]"#, #"["eq","x",1]"#].map(Self.tree)
        let two = AnswerForm(content: .list([trees[0], trees[2]]), isApproximate: false)
        #expect(
            AnswerView.spoken(two, remark: [.everyNumberExcept])
                == "Every number except x equals negative 1 and x equals 1.")
        let three = AnswerForm(content: .list(trees), isApproximate: false)
        #expect(
            AnswerView.spoken(three, remark: [.everyNumberExcept])
                == "Every number except x equals negative 1, x equals 0 and x equals 1.")
        let plain = AnswerView(form: form, sentence: nil, pointSize: 20) {}
        let led = AnswerView(form: form, sentence: nil, remark: line.state.remark, pointSize: 20) {}
        let heights = [ImageRenderer(content: plain).cgImage?.height, ImageRenderer(content: led).cgImage?.height]
            .compactMap(\.self)
        #expect(heights.count == 2 && heights[0] < heights[1])
    }

    @Test func withTheEngineThisBuildHasALineThatNeedsItSaysSoAndArithmeticIsWorkedOut() async throws {
        let symbolic = try Self.typed(["x", "plus", "1"], over: AbsentEngine())
        await symbolic.settle()
        #expect(symbolic.lines[0].state.sentence == "This could not be worked out. Opening the app again may help.")
        let native = try Self.typed(["1", "plus", "2"], over: AbsentEngine())
        await native.settle()
        #expect(native.shown.form(of: native.lines[0])?.content == .maths(try Self.tree("3")))
    }

    @Test func theScreenRendersWithABadgesLine() async throws {
        let session = try Self.typed(Self.squareLessOne)
        try Self.selectAll(session)
        session.run(try #require(session.offers.first))
        await session.settle()
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }

    static func tree(_ expression: String) throws -> ExpressionTree {
        try ExpressionTree(writing: try structure(expression), ids: IdentitySource())
    }
}
