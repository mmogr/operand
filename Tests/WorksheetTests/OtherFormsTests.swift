import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A result the engine gave alone asks for its other forms when tapped; they
/// are taken in only while the line still holds that result, make no step
/// to undo, and the tap that asked for them lands on the second form.
@Suite(.timeLimit(.minutes(1)))
struct OtherFormsTests {
    private static func simplify(_ expression: String) throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try Typed.structure(expression), arguments: [])
    }

    private static func result(_ forms: [(String, Bool)]) throws -> EngineResult {
        let all = try forms.map { EngineResult.Form(try Typed.structure($0.0), isApproximate: $0.1) }
        return EngineResult(all[0], otherForms: Array(all.dropFirst()), check: .unchecked)
    }

    /// √8, answered by the engine as 2√2 alone.
    private static func rootOfEight() async throws -> Worksheet {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#)
        let answer = Answer.result(try result([(#"["mul",2,["sqrt",2]]"#, false)]))
        return typed.answering(typed.lines[0].id, try simplify(#"["sqrt",8]"#), with: answer)
    }

    private static let decimal = (#"["decimal",282842712474619009760337744842,29]"#, true)

    @Test func onlyAnExactResultTheEngineGaveAloneAsksForItsOtherForms() async throws {
        let worksheet = try await Self.rootOfEight()
        #expect(worksheet.lines[0].state.formsToAsk == FormsRequest(try Typed.structure(#"["mul",2,["sqrt",2]]"#)))
        let request = try Self.simplify(#""x""#)
        for state in [
            LineState.answered(.result(try Self.result([(#""x""#, false), (#""x""#, false)])), for: request),
            .answered(.result(try Self.result([Self.decimal])), for: request),
            .answered(.number(try Typed.number(#"["div",1,3]"#)), for: request),
            .answered(.failed(.notDefined), for: request), .waiting(request), .asTyped,
        ] {
            #expect(state.formsToAsk == nil, "\(state)")
        }
    }

    @Test func aResultKeepsItsRemarkAsItsOtherFormsAreTakenInAndInTheSavedForm() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#)
        let request = try Self.simplify(#"["sqrt",8]"#)
        let form = EngineResult.Form(try Typed.structure(#"["mul",2,["sqrt",2]]"#))
        let worksheet = typed.answering(
            typed.lines[0].id, request,
            with: .result(EngineResult(form, check: .symbolic, remark: .realSolutionsOnly)))
        let found = try Self.result([(#"["mul",2,["sqrt",2]]"#, false), Self.decimal])
        let taken = worksheet.takingForms(worksheet.lines[0].id, of: request, found)
        #expect(taken.lines[0].state.forms.count == 2)
        #expect(taken.lines[0].state.remark == .realSolutionsOnly)
        let saved = try taken.saved()
        #expect(try Worksheet(saved: saved).lines[0].state == taken.lines[0].state)
        // One this reader does not have is let go, and the line asks again.
        let text = SavedExample.text(saved)
        let planted = text.replacing("real-solutions-only", with: "planted")
        #expect(planted != text)
        #expect(try Worksheet(saved: SavedExample.bytes(planted)).lines[0].state == .waiting(request))
    }

    @Test func whatIsSaidOfTheOtherNamesIsSavedAndAnAnswerSavedWithoutItOpensAsItWas() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#)
        let request = try Self.simplify(#"["sqrt",8]"#)
        let form = EngineResult.Form(try Typed.structure(#"["eq","x",["mul",3,"a"]]"#))
        // The last is what was given and saved before there was anything to say.
        for remark in [
            EngineResult.Remark.notWhereItDividesByZero, .notWhereARootIsNegative,
            .notWhereItDividesByZeroOrARootIsNegative, .othersLeftOut,
            .othersLeftOutAndNotWhereItDividesByZero, nil,
        ] {
            let answered = typed.answering(
                typed.lines[0].id, request, with: .result(EngineResult(form, check: .symbolic, remark: remark)))
            let saved = try answered.saved()
            #expect(SavedExample.text(saved).contains(#""\#(remark?.rawValue ?? "remark")"#) == (remark != nil))
            let opened = try Worksheet(saved: saved)
            #expect(opened.lines[0].state == answered.lines[0].state)
            #expect(opened.lines[0].state.remark == remark)
        }
    }

    @Test func theFormsAreTakenInAfterTheFirstAndMakeNoStepToUndo() async throws {
        let worksheet = try await Self.rootOfEight()
        let history = History(worksheet)
        let found = try Self.result([(#"["mul",2,["sqrt",2]]"#, false), Self.decimal])
        let taken = history.takingForms(worksheet.lines[0].id, of: try Self.simplify(#"["sqrt",8]"#), found)
        let held = try Self.result([(#"["mul",2,["sqrt",2]]"#, false), Self.decimal])
        #expect(taken.present.lines[0].state == .answered(.result(held), for: try Self.simplify(#"["sqrt",8]"#)))
        #expect(taken.present.lines[0].state.forms.map(\.isApproximate) == [false, true])
        #expect(taken.undone() == nil)
    }

    @Test func formsForAnotherQuestionOrAnotherFirstFormAreSetAside() async throws {
        let worksheet = try await Self.rootOfEight()
        let id = worksheet.lines[0].id
        let found = try Self.result([(#"["mul",2,["sqrt",2]]"#, false), Self.decimal])
        #expect(worksheet.takingForms(id, of: try Self.simplify(#"["sqrt",9]"#), found) == worksheet)
        let other = try Self.result([(#"["sqrt",8]"#, false), Self.decimal])
        #expect(worksheet.takingForms(id, of: try Self.simplify(#"["sqrt",8]"#), other) == worksheet)
        let edited = try await worksheet.changing(.editLine(id, try Typed.tree(#"["sqrt",9]"#)))
        #expect(edited.takingForms(id, of: try Self.simplify(#"["sqrt",8]"#), found) == edited)
    }

    @Test func theTapThatAskedForTheFormsLandsOnTheSecond() async throws {
        let worksheet = try await Self.rootOfEight()
        var shown = ShownForms()
        shown.turn(worksheet.lines[0])
        #expect(shown.form(of: worksheet.lines[0])?.content == .maths(try Typed.tree(#"["mul",2,["sqrt",2]]"#)))
        let found = try Self.result([(#"["mul",2,["sqrt",2]]"#, false), Self.decimal])
        let taken = worksheet.takingForms(worksheet.lines[0].id, of: try Self.simplify(#"["sqrt",8]"#), found)
        shown.turn(taken.lines[0])
        #expect(shown.form(of: taken.lines[0]) == AnswerForm(content: .text("2.828427125"), isApproximate: true))
    }
}
