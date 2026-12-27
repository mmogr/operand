import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A family of solutions is shown with a letter for any whole number, and
/// says beneath what the letter is, on screen and to VoiceOver.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct FamilySessionTests {
    private static let keys = ["sine", "x", "next slot", "equals", "0"]
    private static let twoPiK = #"["mul",2,["constant","whole-number"],["constant","pi"]]"#

    private static func solved(_ form: String, remark: EngineResult.Remark) async throws -> Session {
        let meaning = try LineTests.typed(keys).tree.read()
        let solve = EngineRequest(
            operation: .solve, expression: meaning, arguments: [try SessionTests.structure(#""x""#)])
        let family = EngineResult.Form(try SessionTests.structure(form))
        let engine = ScriptedEngine(script: [solve: .result(EngineResult(family, check: .symbolic, remark: remark))])
        let session = try SessionTests.typed(keys, over: engine)
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        return session
    }

    @Test func aFamilyOfSolutionsNamesItsWholeNumberOnScreenAndToVoiceOver() async throws {
        let session = try await Self.solved(
            #"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#, remark: [.anyWholeNumber])
        let line = session.lines[1]
        let letter = try #require(session.history.present.wholeNumberName(for: line))
        #expect(letter.text == "k")
        let form = try #require(session.shown.form(of: line, wholeNumber: letter))
        #expect(form.content == .maths(try SessionTests.tree(#"["eq","x",["mul","k",["constant","pi"]]]"#)))
        #expect(
            AnswerView.spoken(form, remark: line.state.remark, wholeNumber: letter)
                == "x equals k pi. Here k is any whole number.")
        // A tap on it asks for no other form, and turns it to none.
        session.turn(line)
        await session.settle()
        #expect(session.lines[1].state == line.state && line.state.forms.count == 1)
        let plain = AnswerView(form: form, sentence: nil, pointSize: 20) {}
        let remarked = AnswerView(
            form: form, sentence: nil, remark: line.state.remark, wholeNumber: letter, pointSize: 20
        ) {}
        let heights = [
            ImageRenderer(content: plain).cgImage?.height, ImageRenderer(content: remarked).cgImage?.height,
        ].compactMap(\.self)
        #expect(heights.count == 2 && heights[0] < heights[1])
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }

    @Test func twoFamiliesAreAListAndEachRemarkSaysWhatItsWholeNumberIs() async throws {
        let session = try await Self.solved(
            #"["list",["eq","x",\#(Self.twoPiK)],["eq","x",["add",["div",["constant","pi"],2],\#(Self.twoPiK)]]]"#,
            remark: [.anyWholeNumber, .realSolutionsOnly])
        let line = session.lines[1]
        let letter = try #require(session.history.present.wholeNumberName(for: line))
        let form = try #require(session.shown.form(of: line, wholeNumber: letter))
        #expect(
            AnswerView.spoken(form, remark: line.state.remark, wholeNumber: letter)
                == "x equals 2 k pi, x equals pi over 2 plus 2 k pi. Here k is any whole number. "
                + "Only the real solutions are listed. There may be complex ones.")
        let other = try #require(Name("n"))
        #expect(
            AnswerView.text([.anyWholeNumberButZero], other) == "Here n is any whole number except 0.")
        #expect(
            AnswerView.text([.anyWholeNumberButZero, .realSolutionsOnly], nil)
                == "Here k is any whole number except 0. Only the real solutions are listed. There may be complex ones."
        )
    }
}
