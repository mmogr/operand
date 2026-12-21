import ExpressionCore
import Testing

@testable import Worksheet

/// A line is shown in its answer's first form, a tap turns it to the next
/// and after the last back to the first, and a new answer starts again.
struct ShownFormsTests {
    static func line(_ expression: String) async throws -> Line {
        try await Worksheet().typing(expression).lines[0]
    }

    @Test func aTapTurnsALineThroughItsFormsAndBackToTheFirst() async throws {
        let line = try await Self.line(#"["div",7,2]"#)
        var shown = ShownForms()
        var seen: [AnswerForm.Content?] = []
        for _ in 0..<4 {
            seen.append(shown.form(of: line)?.content)
            shown.turn(line)
        }
        let forms = line.state.forms.map(\.content)
        #expect(forms.count == 3)
        #expect(seen == forms + [forms[0]])
    }

    @Test func aLineWithOneFormOrNoneIsNotTurned() async throws {
        var shown = ShownForms()
        let seven = try await Self.line("7")
        shown.turn(seven)
        #expect(shown == ShownForms())
        #expect(shown.form(of: seven)?.content == .maths(try Typed.tree("7")))
        let unread = try Worksheet().applying(
            .insertLine(try Typed.unfinished(), origin: nil, section: Worksheet().sections[0].id, index: 0)
        ).lines[0]
        shown.turn(unread)
        #expect(shown.form(of: unread) == nil)
    }

    @Test func aLineWhoseAnswerChangesIsShownInItsFirstFormAgain() async throws {
        let typed = try await Worksheet().typing(#"["div",1,3]"#)
        var shown = ShownForms()
        shown.turn(typed.lines[0])
        #expect(shown.form(of: typed.lines[0])?.isApproximate == true)
        let edited = try await typed.changing(.editLine(typed.lines[0].id, try Typed.tree(#"["div",1,4]"#)))
        #expect(shown.form(of: edited.lines[0])?.content == .maths(try Typed.tree(#"["div",1,4]"#)))
    }
}
