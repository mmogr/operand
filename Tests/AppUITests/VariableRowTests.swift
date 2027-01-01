import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A name's value as the Variables panel shows it, in a window, as VoiceOver finds
/// it, which reads what is shown.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct VariableRowTests {
    /// The rows of a session, 360 points wide.
    @MainActor private struct Panel {
        let window: NSWindow

        init(_ session: Session) {
            let panel = Rows(session: session).frame(width: 360, height: 600)
            window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 360, height: 600), styleMask: [.borderless], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: panel)
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
            )
        }

        /// What is read of the name `name` once that is `expected`, or what it is
        /// when the test has waited for as long as it does.
        func value(of name: String, once expected: String) async throws -> String? {
            var read: String?
            for _ in 0..<150 where read != expected {
                window.contentView?.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(20))
                read = Self.all(in: window.contentView!).first { $0.accessibilityLabel?() == name }.flatMap {
                    $0.perform(NSSelectorFromString("accessibilityValue"))?.takeUnretainedValue() as? String
                }
            }
            return read
        }

        private static func all(in element: AnyObject) -> [AnyObject] {
            [element] + (element.accessibilityChildren?() ?? []).flatMap { all(in: $0 as AnyObject) }
        }
    }

    /// The panel's rows, which follow the session as they do there. A Mac's list
    /// keeps what is in its rows to itself.
    private struct Rows: View {
        let session: Session

        var body: some View {
            VStack {
                ForEach(session.history.present.variables(in: session.shown)[0].names, id: \.line) { variable in
                    VariableRow(variable: variable) {
                        session.askForDecimal(of: variable.line)
                    } choose: {
                    }
                }
            }
        }
    }

    /// A power of a fraction is a fraction of 200 digits, which the line has and turns
    /// from, and which no row has room for.
    @Test func aNumberWiderThanItsRowIsShownAsItsDecimal() async throws {
        let session = try SessionTests.typed(
            ["a", "defined as", "1", "divide", "3", "execute", "b", "defined as", "brackets", "2", "0", "1", "divide"]
                + ["2", "0", "0", "close brackets", "power", "9", "0"], over: ScriptedEngine())
        await session.settle()
        let forms = session.lines[1].state.forms
        #expect(session.shown.form(of: session.lines[1]) == forms[0] && forms[1].isApproximate)
        let panel = Panel(session)
        let decimal = AnswerView.spoken(forms[1])
        #expect(decimal.hasPrefix("approximately 1.56"))
        #expect(try await panel.value(of: "b", once: decimal) == decimal)
        #expect(try await panel.value(of: "a", once: "1 over 3") == "1 over 3")
        session.turn(session.lines[0])
        let third = "approximately 0.3333333333"
        // One that is not such a number is read as itself, whatever its row held before.
        let turned = session.history.present.variables(in: session.shown)[0].names[0]
        #expect(VariableRow.spoken(turned, isTooWide: true) == third)
        #expect(try await panel.value(of: "a", once: third) == third)
    }

    /// The engine gives such a number with no decimal, which is asked for once the
    /// number is seen to be too wide, and the line goes on showing the number.
    @Test func theDecimalOfANumberTheEngineGaveIsAskedForWhereTheNumberIsTooWide() async throws {
        let digits = String(repeating: "7", count: 60)
        let long = try SessionTests.structure(#"["mul",\#(digits),["sqrt",3]]"#)
        let request = EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["sqrt",12]"#), arguments: [])
        let decimal = EngineResult.Form(try SessionTests.structure(#"["decimal",125,1]"#), isApproximate: true)
        let engine = ScriptedEngine(
            script: [request: .result(EngineResult(.init(long), check: .unchecked))],
            forms: [FormsRequest(long): .result(EngineResult(.init(long), otherForms: [decimal], check: .unchecked))])
        let session = try SessionTests.typed(["b", "defined as", "square root", "1", "2"], over: engine)
        await session.settle()
        let line = session.lines[0]
        #expect(line.state.forms.count == 1)
        #expect(try await Panel(session).value(of: "b", once: "approximately 12.5") == "approximately 12.5")
        #expect(session.shown.form(of: session.lines[0])?.content == line.state.forms[0].content)
    }

    @Test func whereAValueHoldsIsReadAfterItAsAtItsLine() async throws {
        let request = EngineRequest(
            operation: .simplify, expression: try SessionTests.structure(#"["integral",["exp",["mul","a","x"]],"x"]"#),
            arguments: [])
        let form = EngineResult.Form(try SessionTests.structure(#"["div",["exp",["mul","a","x"]],"a"]"#))
        let condition = try EngineResult.Condition.decode(in: Array(#"[["ne","a",0]]"#.utf8), at: 0).condition
        let result = EngineResult(form, check: .symbolic, onlyWhere: condition)
        var worksheet = try Worksheet().applying(
            .insertLine(
                try ExpressionTree(
                    writing: .operation(.define, [.name(Name("g")!), request.expression]), ids: IdentitySource()),
                origin: nil, section: Worksheet().sections[0].id, index: 0))
        let line = worksheet.sections[0].lines[0]
        #expect(line.state == .waiting(request))
        worksheet = worksheet.answering(line.id, request, with: .result(result))
        let variable = try #require(worksheet.variables()[0].names.first)
        let read = VariableRow.spoken(variable)
        #expect(variable.condition != nil && read.hasSuffix(" Only where a is not equal to 0."), "\(read)")
    }
}
