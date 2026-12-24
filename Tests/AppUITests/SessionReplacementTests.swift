import EngineInterface
import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A tap on Substitute asks what goes in place of the name: the keypad fills
/// a slot of the session's, the line acted on is set aside as it was, and
/// `EXE` adds the line the operation makes; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionReplacementTests {
    /// A session over `engine` with `1` and then `x² − 1` typed, the second
    /// selected whole, and what goes in place of `x` asked for.
    static func asking(
        over engine: any Engine = ScriptedEngine(), saving: any WorksheetSaving = UnsavedWorksheet()
    ) throws -> Session {
        let session = Session(.started, engine: engine, saving: saving)
        try press(["1", "execute"] + SessionTests.squareLessOne, in: session)
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Substitute for x" }))
        return session
    }

    private static func press(_ names: [String], in session: Session) throws {
        for name in names { session.press(try LineTests.key(name)) }
    }

    /// Nothing was added, and the keypad edits the line `editing`, as it is
    /// in the worksheet.
    private static func isClosed(_ session: Session, lines: [Worksheet::Line]) -> Bool {
        session.replacing == nil && session.lines.map(\.expression) == lines.map(\.expression)
            && session.editor.tree == session.history.present.line(session.editing)?.expression
    }

    @Test func aTapOnTheBadgeAsksAndTheKeypadFillsTheSlotAndNotTheLine() throws {
        let session = try Self.asking()
        let (lines, steps) = (session.lines, session.history.stepsMade)
        let asked = try #require(session.replacing)
        #expect(asked.replacement.offer.badge == "Substitute for x" && asked.replacement.source == session.editing)
        #expect(session.editor.tree == .empty && session.offers.isEmpty)
        try Self.press(["y", "plus", "fraction", "1", "next slot", "2"], in: session)
        #expect(try session.editor.tree.read() == (try SessionTests.structure(#"["add","y",["div",1,2]]"#)))
        #expect(session.lines == lines && session.history.stepsMade == steps)
        #expect(session.lineEditor.tree == lines[1].expression && session.lineEditor.selection != nil)
        // The slot is edited as a line is: a tap moves its caret, and a backspace takes from it.
        session.tapReplacement(at: Cursor(slot: .root, offset: 1))
        try Self.press(["backspace", "x"], in: session)
        #expect(try session.editor.tree.read() == (try SessionTests.structure(#"["add","x",["div",1,2]]"#)))
        session.doubleTapReplacement(at: Cursor(slot: .root, offset: 0))
        #expect(session.editor.selection != nil && session.offers.isEmpty)
        #expect(session.lines == lines)
        // Nothing is offered here whatever is selected, so nothing says why.
        try Self.press(["x", "is less than", "2"], in: session)
        session.tapReplacement(at: session.editor.cursor)
        session.select(try #require(session.editor.path.last))
        #expect(try session.editor.tree.read().isInequality && session.editor.path.count > 1)
        #expect(session.noOffers == nil)
    }

    @Test func exeAddsTheLineInOneStepToUndoAndGivesTheKeypadBackTheLineActedOn() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let request = EngineRequest(
            operation: .substitute, expression: meaning,
            arguments: [try SessionTests.structure(#""x""#), try SessionTests.structure("2")])
        let three = EngineResult(EngineResult.Form(try SessionTests.structure("3")), check: .unchecked)
        let session = try Self.asking(over: ScriptedEngine(script: [request: .result(three)]))
        let (lines, steps, edited) = (session.lines, session.history.stepsMade, session.lineEditor)
        try Self.press(["2", "execute"], in: session)
        await session.settle()
        #expect(session.replacing == nil && session.editor.tree == edited.tree)
        #expect(session.editor.selection == edited.selection && session.editing == lines[1].id)
        #expect(session.lines.count == 3 && session.history.stepsMade == steps + 1)
        let made = session.lines[2]
        #expect(made.state == .answered(.result(three), for: request) && made.origin?.source == lines[1].id)
        #expect(made.origin.flatMap(OperationCaption.name) == "Substitute for x")
        #expect(made.origin?.replacement?.spokenForm() == "x equals 2")
        session.undo()
        #expect(session.lines.map(\.expression) == lines.map(\.expression))
    }

    @Test func exeDoesNothingWhileTheSlotIsEmptyOrDoesNotRead() throws {
        let session = try Self.asking()
        let lines = session.lines
        try Self.press(["execute"], in: session)
        #expect(session.replacing != nil && session.replacementRefusal == nil && session.lines == lines)
        try Self.press(["1", "plus", "execute"], in: session)
        let refusal = try #require(session.replacementRefusal)
        #expect(LineState.refused(refusal).unreadablePart != nil && !refusal.sentence.isEmpty)
        #expect(session.replacing != nil && session.lines == lines)
        try Self.press(["backspace", "equals", "2", "execute"], in: session)
        #expect(session.replacementRefusal == .notAnExpression)
        #expect(session.replacing != nil && session.lines == lines)
    }

    @Test func cancelOrATouchOnAnyLineClosesItAndAddsNothing() throws {
        let start = Cursor(slot: .root, offset: 0)
        let actions: [(name: String, act: (Session) -> Void)] = [
            ("cancel", { $0.cancelReplacement() }),
            ("tap on another line", { $0.tap($0.lines[0].id, at: start) }),
            ("tap on the line", { $0.tap($0.lines[1].id, at: start) }),
            ("double tap", { $0.doubleTap($0.lines[0].id, at: start) }),
            ("drag", { $0.drag($0.lines[0].id, from: start, to: Cursor(slot: .root, offset: 1)) }),
        ]
        for (name, act) in actions {
            let session = try Self.asking()
            let (lines, steps) = (session.lines, session.history.stepsMade)
            try Self.press(["2"], in: session)
            act(session)
            #expect(Self.isClosed(session, lines: lines) && session.history.stepsMade == steps, "\(name)")
            #expect(
                session.editing
                    == (["tap on another line", "double tap", "drag"].contains(name) ? lines[0].id : lines[1].id))
        }
    }

    @Test func anUndoClosesItAloneAndTheNextUndoTakesAStepBack() throws {
        let session = try Self.asking()
        let history = session.history
        try Self.press(["2"], in: session)
        #expect(session.canUndo && !session.canRedo)
        session.undo()
        #expect(Self.isClosed(session, lines: history.present.sections.flatMap(\.lines)))
        #expect(session.history == history && session.editor.selection != nil)
        session.undo()
        #expect(session.history.depth == history.depth - 1)
    }

    @Test func aRedoWhileItIsOpenDoesNothingAndTheStepIsThereToRedoOnceItIsClosed() throws {
        let session = try Self.asking()
        session.cancelReplacement()
        // Back to `x²`, as `x² −` does not read.
        session.undo()
        session.undo()
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.replacing != nil }))
        try Self.press(["2"], in: session)
        let history = session.history
        session.redo()
        #expect(session.replacing != nil && !session.canRedo && session.history == history)
        session.undo()
        #expect(session.canRedo && session.history == history)
        session.redo()
        #expect(session.history.depth == history.depth + 1)
    }

    @Test func whatElseHappensLeavesItOpenAndTheLineAsItWas() async throws {
        let actions: [(name: String, act: (Session) -> Void)] = [
            (
                "fold and unfold",
                { session in
                    let section = session.history.present.sections[0].id
                    session.toggle(section)
                    session.toggle(section)
                }
            ),
            ("a title", { $0.retitle($0.history.present.sections[0].id, "Title") }),
            ("a divider", { $0.insertDivider() }),
            ("an answer turned", { $0.turn($0.lines[0]) }),
            ("a cancel of a line that waits", { $0.cancel($0.lines[1].id) }),
            ("leaving the app", { $0.saveNow() }),
        ]
        for (name, act) in actions {
            let session = try Self.asking()
            let lines = session.lines
            try Self.press(["2"], in: session)
            let typed = session.editor.tree
            act(session)
            await session.settle()
            #expect(session.replacing != nil && session.editor.tree == typed, "\(name)")
            #expect(session.lines.map(\.expression) == lines.map(\.expression), "\(name)")
            #expect(session.history.present.sections.count == 1, "\(name)")
            session.press(.keypad(.execute))
            #expect(session.lines.count == lines.count + 1, "\(name)")
        }
    }

    @Test func leavingTheAppSavesTheWorksheetWithoutWhatIsAskedFor() async throws {
        let store = MemoryStore()
        let session = try Self.asking(saving: store)
        try Self.press(["2"], in: session)
        session.saveNow()
        await session.settle()
        let opened = Session(try await store.opening(), engine: ScriptedEngine(), saving: MemoryStore())
        #expect(opened.replacing == nil && opened.lines.map(\.expression) == session.lines.map(\.expression))
    }

    @Test func whileTheEngineLoadsTheSlotIsFilledAndTheLineWaits() async throws {
        let engine = ScriptedEngine(state: .loading)
        let session = try Self.asking(over: engine)
        try Self.press(["2", "execute"], in: session)
        guard case .waiting(let request) = session.lines[2].state else {
            Issue.record("the line does not wait")
            return
        }
        #expect(request.operation == .substitute)
        await engine.load(.ready)
        await session.settle()
        #expect(await engine.events.contains(.ended(request)))
    }

    @Test func theRowAndTheLineItMadeRender() async throws {
        let session = try Self.asking()
        func isDrawn() -> Bool {
            ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844)).cgImage != nil
        }
        #expect(isDrawn())
        try Self.press(["1", "plus"], in: session)
        #expect(isDrawn())
        try Self.press(["y", "execute"], in: session)
        await session.settle()
        #expect(session.lines.count == 3 && isDrawn())
    }
}
