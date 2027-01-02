import EngineInterface
import ExpressionCore
import Keypad
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A system is solved from the button at the end of its line, for the letters its tool names
/// or for others that are chosen above the keypad, in one step to undo.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SolvedSystemSessionTests {
    /// `x + y = 3, x − y = 1`.
    static let two = [
        "system of equations", "x", "plus", "y", "equals", "3", "next slot", "x", "minus", "y", "equals", "1",
    ]
    /// `y = a·x + b, y = 0`.
    private static let line = [
        "system of equations", "y", "equals", "a", "times", "x", "plus", "b", "next slot", "y", "equals", "0",
    ]

    private static func tools(_ session: Session) -> [LineTool] { session.tools(plot: {}, showExample: { _ in }) }

    private static func tap(_ text: String, _ session: Session) throws {
        try #require(tools(session).first { $0.text == text }).action()
    }

    /// With the caret in it and with the whole of it selected, and first in both, with
    /// Plot after it. Nothing that cannot be done to a system is there.
    @Test func solveIsTheFirstToolOfASystem() throws {
        let session = try SessionTests.typed(Self.two)
        #expect(Self.tools(session).isEmpty)
        session.openTools()
        #expect(Self.tools(session).map(\.text) == ["Solve for x and y", "Plot", "Add row", "Select line"])
        session.selectLine()
        #expect(Self.tools(session).filter { $0.kind == .action }.map(\.text) == ["Solve for x and y", "Plot"])
        let named = try SessionTests.typed(Self.line)
        named.openTools()
        #expect(
            Self.tools(named).map(\.text) == ["Solve for x and y", "Other letters…", "Plot", "Add row", "Select line"])
        #expect(Self.tools(named)[1].name == "Solve for other letters")
        // A row not typed yet has nothing to solve.
        let blank = try SessionTests.typed(Array(Self.two.prefix(7)))
        blank.openTools()
        #expect(Self.tools(blank).map(\.text) == ["Add row", "Select line"])
    }

    @Test func aSystemIsSolvedInOneStepAndUndoneInOne() async throws {
        let session = try SessionTests.typed(
            Self.two, over: ScriptedEngine.answeringExamples(endless: ExampleRequest.all[0].request))
        session.openTools()
        let depth = session.history.depth
        try Self.tap("Solve for x and y", session)
        await session.settle()
        #expect(session.lines.count == 2 && session.history.depth == depth + 1)
        let solved = session.lines[1]
        #expect(session.solved == solved.id)
        #expect(solved.origin.flatMap(OperationCaption.name) == "Solve for x and y")
        #expect(session.said(of: solved) == "x equals 2, y equals 1")
        // The keypad is back in the system, with no bubble over the line it made.
        #expect(session.editing == session.lines[0].id && session.editor.selection == nil)
        #expect(Self.tools(session).isEmpty && session.editor.offersTools)
        // So it is where the whole of it was selected.
        session.selectLine()
        try Self.tap("Solve for x and y", session)
        #expect(session.lines.count == 3 && session.editor.selection == nil && Self.tools(session).isEmpty)
        session.undo()
        session.undo()
        #expect(session.lines.count == 1 && session.canRedo)
        session.redo()
        #expect(session.lines.count == 2)
    }

    @Test func aSystemBeingSolvedIsStoppedByACancel() async throws {
        let request = try #require(
            ExampleRequest.all.first {
                $0.request.arguments == [.operation(.list, ["x", "y"].map { .name(Name($0)!) })]
            }
        ).request
        let engine = ScriptedEngine.answeringExamples(endless: request)
        let session = try SessionTests.typed(Self.two, over: engine)
        session.openTools()
        try Self.tap("Solve for x and y", session)
        await engine.wait(for: .began(request))
        session.cancel(session.lines[1].id)
        await session.settle()
        #expect(session.lines[1].state == .stopped(request))
        session.undo()
        #expect(session.lines.count == 1)
    }

    @Test func otherLettersAreTurnedOnAndOffAndTheKeypadSolvesForThem() throws {
        let session = try SessionTests.typed(Self.line)
        session.openTools()
        let steps = session.history.stepsMade
        try Self.tap("Other letters…", session)
        #expect(session.choosing?.offer?.badge == "Solve for x and y")
        #expect(Self.tools(session).isEmpty && session.offers.isEmpty && session.canUndo && !session.canRedo)
        // Only EXE does anything, and no key types into the line.
        let typed = session.editor.tree
        for name in ["x", "system of equations", "backspace", "next slot"] {
            let key = try LineTests.key(name)
            #expect(!session.carriesOut(key), "\(name)")
            session.press(key)
        }
        session.emptyLine()
        session.insertDivider()
        #expect(session.editor.tree == typed && session.history.stepsMade == steps && session.choosing != nil)
        for name in ["x", "y"] { session.toggle(Name(name)!) }
        #expect(session.choosing?.offer == nil && !session.carriesOut(.keypad(.execute)))
        session.press(.keypad(.execute))
        #expect(session.choosing != nil && session.lines.count == 1)
        session.toggle(Name("b")!)
        session.press(.keypad(.execute))
        #expect(session.choosing == nil && session.lines.count == 2)
        #expect(session.lines[1].origin.flatMap(OperationCaption.name) == "Solve for b")
        #expect(session.history.stepsMade == steps + 1 && session.editor.tree == typed)
    }

    /// Cancel, a touch on a line and an undo each close it with nothing added, and the undo
    /// takes back no step.
    @Test func theChoiceIsClosedWithNothingAdded() throws {
        let closings: [(String, (Session, SystemUndo) -> Void)] = [
            ("cancel", { session, _ in session.stopAsking() }),
            ("a touch", { session, _ in session.tap(session.editing, at: session.editor.cursor) }),
            ("undo", { _, undo in undo.undo() }),
            ("the system's undo", { session, _ in session.undo() }),
        ]
        for (name, close) in closings {
            let session = try SessionTests.typed(Self.line)
            let (undo, _) = SystemUndoTests.kept(session)
            session.openTools()
            try Self.tap("Other letters…", session)
            undo.follow()
            session.toggle(Name("a")!)
            let history = session.history
            close(session, undo)
            #expect(session.choosing == nil && session.history == history, "\(name)")
            #expect(session.canUndo && session.lines.count == 1, "\(name)")
        }
    }

    /// The letter with the value is no key of the row, and both lines say why.
    @Test func aLetterWithAValueAboveIsNotOffered() throws {
        let session = try SessionTests.typed(["a", "defined as", "2", "execute"] + Self.line)
        #expect(session.lines[1].sentence == "a is 2, from above")
        session.openTools()
        session.chooseLetters()
        #expect(session.choosing?.letters.map(\.text) == ["x", "y", "b"])
        session.solveForChosen()
        #expect(session.lines[2].valuesAbove == "a is 2, from above" && session.lines[2].sentence == nil)
        // It is no name for a slider to have moved meanwhile.
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 0))
        session.chooseLetters()
        session.delete(session.lines[0].id)
        #expect(session.choosing == nil)
    }

    /// Neither the list getting taller, as the row of letters goes, nor the answer coming shows
    /// the edited line again, until a key or a touch does.
    @Test func theLineThatSolvesASystemIsShownUntilAKeyOrATouch() throws {
        let session = try SessionTests.typed(Self.two)
        let (line, worksheet) = (session.editing, session.history.present)
        let row = EditedRow(height: .init(line: line, points: 300), room: 200)
        _ = row.isShown(at: CGSize(width: 300, height: 200), in: worksheet)
        let was = EditedRow.Height(line: line, points: 100)
        for ends in [EditedRow.isToBeShown, EditedRow.scrolledByHand] {
            row.solved = line
            #expect(!row.isShown(at: CGSize(width: 300, height: 260), in: worksheet))
            #expect(!row.isShownAgain(after: was, in: worksheet))
            ends(row)()
            #expect(row.solved == nil && row.isShown(at: CGSize(width: 300, height: 200), in: worksheet))
        }
    }

    /// All of the line is in view, moved as little as does that, and of a taller one the end,
    /// where its answer is, however often it is shown.
    @Test func theLineThatSolvesASystemIsInViewOrItsAnswerIs() {
        for (row, shift) in [
            (10.0...90.0, 0.0), (-20...60, -20), (70...130, 30), (0...100, 0), (-5...95, -5), (50...170, 70),
            (-20...100, 0), (-90...30, -70),
        ] {
            #expect(LinesInPlace.shift(toShow: row, in: 0...100) == shift, "\(row)")
        }
    }

    /// The row is drawn at the usual and the largest text, on the narrowest screen.
    @Test func theRowOfLettersRenders() throws {
        let session = try SessionTests.typed(Self.line)
        session.openTools()
        session.chooseLetters()
        let choice = try #require(session.choosing)
        for size in [DynamicTypeSize.large, .accessibility5] {
            let row = LettersRow(session: session, choice: choice, pointSize: 22)
            let drawn = try #require(
                ImageRenderer(content: row.frame(width: 375).environment(\.dynamicTypeSize, size)).cgImage)
            #expect(drawn.width == 375 && drawn.height > 60)
        }
    }
}
