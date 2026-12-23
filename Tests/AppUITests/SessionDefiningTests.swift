import ExpressionCore
import Keypad
import Testing

@testable import AppUI
@testable import Worksheet

/// The key that starts a function's definition: what it types, which name it
/// takes, and where it does nothing; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionDefiningTests {
    private static let key = KeyAction.keypad(.defineFunction)
    private static let defining = ["functions", "define a function", "x"]

    private static func press(_ names: [String], in session: Session) throws {
        for name in names { session.press(try LineTests.key(name)) }
    }

    @Test func aFunctionIsDefinedByItsKeyAndCalledOnTheNextLine() async throws {
        let session = try SessionTests.typed(["functions", "define a function"])
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 3) && session.editor.face.layer == .digits)
        #expect(session.history.depth == 1)
        try Self.press(["x", "power", "2", "execute"], in: session)
        #expect(try session.lines[0].expression.read() == FunctionExampleView.definition)
        try Self.press(["letters", "f", "digits", "brackets", "2"], in: session)
        await session.settle()
        #expect(try session.lines[1].expression.read(with: session.lines[1].names) == FunctionExampleView.call)
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("4")))
        #expect(try SessionTests.tree("4").read() == FunctionExampleView.answer)
        for _ in 0..<session.history.depth { session.undo() }
        #expect(session.lines[0].expression.root.nodes.isEmpty)
    }

    @Test func itTakesTheFirstOfFGAndHTheSectionDoesNotDefineAndThenNone() throws {
        let session = try SessionTests.typed([])
        for name in ["f", "g", "h"] {
            #expect(session.functionToDefine?.text == name && session.carriesOut(Self.key))
            try Self.press(Self.defining, in: session)
            #expect(session.lines.last?.expression.nameDefined?.text == name)
            session.execute()
        }
        #expect(session.functionToDefine == nil && !session.carriesOut(Self.key))
        let lines = session.lines
        session.press(Self.key)
        #expect(session.lines == lines && session.editor.tree.root.nodes.isEmpty)
        // A new section has names of its own.
        try Self.press(["section divider"], in: session)
        #expect(session.functionToDefine?.text == "f")
    }

    /// The name may be taken below the line, or by a value.
    @Test func aNameDefinedBelowOrAsAValueIsTaken() throws {
        let session = try SessionTests.typed(["1", "execute", "letters", "f", "digits", "defined as", "3"])
        session.tap(session.lines[0].id, at: Cursor(slot: .root, offset: 1))
        #expect(!session.carriesOut(Self.key))
        session.press(.edit(.backspace))
        #expect(session.functionToDefine?.text == "g")
    }

    @Test func itDoesNothingOnALineThatHoldsAnythingOrInPlaceOfAName() throws {
        let typed = try SessionTests.typed(["x"])
        let line = typed.lines[0].expression
        typed.press(Self.key)
        #expect(!typed.carriesOut(Self.key) && typed.lines[0].expression == line)
        let asking = try SessionReplacementTests.asking()
        asking.press(Self.key)
        #expect(!asking.carriesOut(Self.key) && asking.editor.tree.root.nodes.isEmpty)
    }
}
