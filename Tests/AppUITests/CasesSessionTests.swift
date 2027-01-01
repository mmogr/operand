import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// An answer in cases in a session: a tap turns all of it, the button opens what is
/// not shown, and neither makes a step to undo.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct CasesSessionTests {
    private static let keys = ["a", "times", "x", "equals", "2"]
    private static let root = #"["div",["sqrt",2],2]"#
    private static let digits = "707106781186547524400844362105"

    /// A session whose second line is solved for x: at a ≠ 0 √2/2, at a = 0 none, and the
    /// engine with the decimals of what `asked` holds.
    private static func session() async throws -> (Session, ScriptedEngine) {
        let meaning = try LineTests.typed(keys).tree.read()
        let solve = EngineRequest(
            operation: .solve, expression: meaning, arguments: [try SessionTests.structure(#""x""#)])
        let reply = #"""
            {"version":\#(EngineCoding.version),"cases":[{"where":[["ne","a",0]],"checked":"symbolically","forms":[\#
            {"expression":["eq","x",\#(root)],"approximate":false}]},{"where":[["eq","a",0]],"failed":"no-solution"}]}
            """#
        guard case .result(let result) = try EngineReply(encoded: Array(reply.utf8), to: solve) else {
            throw EngineError.cancelled
        }
        let exact = EngineResult.Form(try SessionTests.structure(#"["eq","x",\#(root)]"#))
        let decimal = EngineResult.Form(
            try SessionTests.structure(#"["eq","x",["decimal",\#(digits),30]]"#), isApproximate: true)
        let turned = EngineResult(exact, otherForms: [decimal], check: .unchecked)
        let engine = ScriptedEngine(
            script: [solve: .result(result)], forms: [FormsRequest(exact.expression): .result(turned)])
        let session = try SessionTests.typed(keys, over: engine)
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        return (session, engine)
    }

    @Test func aTapTurnsEveryCaseToItsDecimalsAndTheNextTurnsThemBack() async throws {
        let (session, engine) = try await Self.session()
        let exact =
            "Where a is not equal to 0. x equals start fraction, the square root of 2, over 2, end fraction. "
            + "There are other cases."
        let rounded =
            "Where a is not equal to 0. x approximately 0 point 7 0 7 1 0 6 7 8 1 2. "
            + "There are other cases."
        for said in [exact, rounded, exact, rounded] {
            #expect(session.said(of: session.lines[1]) == said)
            session.turn(session.lines[1])
            await session.settle()
        }
        #expect(await engine.formsAsked.count == 1)
        // What came back is saved with the answer, and is there when it is opened.
        let read = try Worksheet(saved: try session.history.present.saved())
        let line = try #require(read.line(session.lines[1].id))
        #expect(line.state == session.lines[1].state && line.state.forms.count == 2)
    }

    @Test func theButtonOpensTheOtherCasesAndClosesThemAndNothingElseChanges() async throws {
        let (session, _) = try await Self.session()
        let (before, edited) = (session.history, session.editing)
        let line = session.lines[1]
        #expect(session.form(of: line, wholeNumber: nil)?.hasOthers == true && !session.shown.showsOtherCases(of: line))
        session.toggleOtherCases(of: line)
        #expect(session.shown.showsOtherCases(of: line) && session.history == before && session.editing == edited)
        // They stay open as the answer is turned.
        session.turn(line)
        await session.settle()
        #expect(session.shown.showsOtherCases(of: session.lines[1]))
        session.toggleOtherCases(of: session.lines[1])
        #expect(!session.shown.showsOtherCases(of: session.lines[1]))
    }

    /// In a row wide enough for both side by side, the line is at the top of it, and there
    /// as the cases open beneath.
    @Test func theLineStaysWhereItIsAsItsOtherCasesOpen() async throws {
        let (session, _) = try await Self.session()
        let line = session.lines[1]
        /// The top of the line in its row, and how tall the row is.
        func drawn() throws -> (top: CGFloat, height: CGFloat) {
            var (top, height) = (CGFloat.nan, CGFloat.nan)
            let row = LineAndAnswer(gap: 27, spacing: 4, wraps: nil, end: 0, isEdited: false) {
                Color.red.frame(width: 80, height: 30).onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .named("row")).minY
                } action: {
                    top = $0
                }
                LineAnswer(session: session, line: line, held: nil, pointSize: 27)
            }
            .coordinateSpace(.named("row"))
            .onGeometryChange(for: CGFloat.self) {
                $0.size.height
            } action: {
                height = $0
            }
            _ = try #require(ImageRenderer(content: row.frame(width: 900)).cgImage)
            return (top, height)
        }
        let closed = try drawn()
        session.toggleOtherCases(of: line)
        let open = try drawn()
        #expect(closed.top == 0 && open.top == 0 && open.height > closed.height + 27)
    }
}
