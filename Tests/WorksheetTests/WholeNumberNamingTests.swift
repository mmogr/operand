import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A family of solutions holds any whole number as a constant, shown by the
/// first letter no line of the worksheet uses, and is saved with the
/// constant and what it says beside it.
@Suite(.timeLimit(.minutes(1)))
struct WholeNumberNamingTests {
    private static let family = #"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#

    /// The worksheet with its first line, which asks the engine, answered
    /// by x = kπ.
    private static func answered(_ typed: Worksheet, remark: EngineResult.Remark) throws -> Worksheet {
        guard case .waiting(let request) = typed.lines[0].state else {
            Issue.record("the line does not ask the engine")
            return typed
        }
        let form = EngineResult.Form(try Typed.structure(family))
        return typed.answering(
            typed.lines[0].id, request, with: .result(EngineResult(form, check: .symbolic, remark: remark)))
    }

    @Test func theLetterIsKUntilALineUsesItAndThenTheNextNoLineUses() async throws {
        let alone = try Self.answered(try await Worksheet().typing(#"["sin","x"]"#), remark: [.anyWholeNumber])
        let line = alone.lines[0]
        #expect(alone.wholeNumberName(for: line) == Name("k"))
        let inK = AnswerForm.Content.maths(try Typed.tree(#"["eq","x",["mul","k",["constant","pi"]]]"#))
        #expect(line.state.forms(wholeNumber: Name("k")).map(\.content) == [inK])
        // A tap on it asks the engine for no other form.
        #expect(line.state.formsToAsk == nil)
        // Shown with no letter given, it is the constant, which is no name.
        #expect(line.state.forms.map(\.content) == [.maths(try Typed.tree(Self.family))])
        let inN = AnswerForm.Content.maths(try Typed.tree(#"["eq","x",["mul","n",["constant","pi"]]]"#))
        #expect(ShownForms().form(of: line, wholeNumber: Name("n"))?.content == inN)
        let used = try Self.answered(
            try await Worksheet().typing(#"["sin","x"]"#, #"["define","k",3]"#, #"["add",["f","n"],1]"#),
            remark: [.anyWholeNumber])
        #expect(used.wholeNumberName(for: used.lines[0]) == Name("m"))
        // The definition of k is not what the answer's whole number is.
        #expect(used.lines[0].state.remark == [.anyWholeNumber])
        #expect(used.variables()[0].names.map(\.name) == [Name("k")])
        // A line with no whole number in its answer has no letter.
        #expect(used.wholeNumberName(for: used.lines[1]) == nil)
        #expect(used.wholeNumberName(for: used.lines[2]) == nil)
    }

    @Test func aLineInKHasItsFamilyShownWithAnotherLetter() async throws {
        let typed = try await Worksheet().typing(#"["sin","k"]"#)
        let answered = try Self.answered(typed, remark: [.anyWholeNumber])
        #expect(answered.wholeNumberName(for: answered.lines[0]) == Name("n"))
    }

    @Test func aFamilyIsSavedWithItsConstantAndItsRemarkAndAsksForNoOtherLetter() async throws {
        for remark in [
            [.anyWholeNumber] as EngineResult.Remark, [.anyWholeNumber, .realSolutionsOnly], [.anyWholeNumberButZero],
            [.anyWholeNumberButZero, .realSolutionsOnly],
        ] {
            let answered = try Self.answered(try await Worksheet().typing(#"["sin","x"]"#), remark: remark)
            let saved = try answered.saved()
            #expect(SavedExample.text(saved).contains(#"["constant","whole-number"]"#), "\(remark)")
            let opened = try Worksheet(saved: saved)
            #expect(opened.lines[0].state == answered.lines[0].state, "\(remark)")
            #expect(opened.lines[0].state.remark == remark)
        }
    }
}
