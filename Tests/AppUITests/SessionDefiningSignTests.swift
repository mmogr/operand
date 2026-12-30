import ExpressionCore
import Keypad
import Testing

@testable import AppUI
@testable import Worksheet

/// `=` typed after `f(x)` on the keypad, which the worksheet settles as it is
/// typed: what the editor then holds, the caret and undo; against the
/// scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionDefiningSignTests {
    private static let head = ["f", "brackets", "x", "close brackets"]

    private static func press(_ names: [String], in session: Session) throws {
        for name in names { session.press(try LineTests.key(name)) }
    }

    @Test func equalsAndWhatItMeansAreOneStepAndTheCaretStays() async throws {
        let session = try SessionTests.typed(Self.head)
        let (before, steps) = (session.lines, session.history.depth)
        try Self.press(["equals"], in: session)
        #expect(session.history.depth == steps + 1)
        #expect(session.lines[0].expression.root.nodes.last?.kind == .defines)
        #expect(session.editor.tree == session.lines[0].expression)
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 3))
        session.undo()
        #expect(session.lines == before && session.editor.tree == before[0].expression)
        session.redo()
        #expect(session.lines[0].expression.root.nodes.last?.kind == .defines)
    }

    @Test func aFunctionTypedWithEqualsIsCalledAndThenEquated() async throws {
        let session = try SessionTests.typed(
            Self.head + ["equals", "x", "power", "2", "execute", "f", "brackets", "3", "close brackets", "execute"]
                + Self.head + ["equals", "4"])
        await session.settle()
        #expect(try session.lines[0].expression.read() == FunctionExampleView.definition)
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("9")))
        #expect(try session.lines[2].reading == SessionTests.structure(#"["eq",["pow","x",2],4]"#))
        #expect(session.editor.tree == session.lines[2].expression)
        try SessionTests.selectAll(session)
        #expect(session.offers.map(\.badge) == ["Solve for x"])
    }

    /// Edited in the middle, the line's sign turns and the caret is where the
    /// key left it.
    @Test func theCaretStaysInsideTheBracketsAsTheSignTurns() throws {
        let session = try SessionTests.typed(Self.head + ["equals", "4"])
        let brackets = SlotReference.slot(.contents, template: session.lines[0].expression.root.nodes[1].id)
        session.tap(session.editing, at: Cursor(slot: brackets, offset: 1))
        for (key, offset, sign) in [
            ("backspace", 0, NodeKind.defines), ("2", 1, .equals), ("backspace", 0, .defines), ("x", 1, .defines),
        ] {
            try Self.press([key], in: session)
            #expect(session.editor.cursor == Cursor(slot: brackets, offset: offset), "\(key)")
            #expect(
                session.editor.tree.root.nodes[2].kind == sign && session.editor.tree == session.lines[0].expression)
        }
    }

    /// What goes in place of a name is no line, so nothing in it defines.
    @Test func inPlaceOfANameTheSignIsAsTyped() throws {
        let session = try SessionReplacementTests.asking()
        try Self.press(Self.head + ["equals", "4"], in: session)
        #expect(session.editor.tree.root.nodes[2].kind == .equals)
        #expect(
            session.replacementRefusal?.sentence
                == "This name before brackets could be a function or a product. Put × between them, or define it above."
        )
        let defined = try SessionTests.typed(Self.head + ["equals", "x", "execute"] + SessionTests.squareLessOne)
        try SessionTests.selectAll(defined)
        defined.run(try #require(defined.offers.first { $0.badge == "Substitute for x" }))
        try Self.press(Self.head + ["equals", "4"], in: defined)
        #expect(defined.replacementRefusal?.sentence == "Only an expression can go in place of a name.")
    }

    /// So `f'(x) =` cannot be typed, and needs no reading.
    @Test func noKeyHasTheMarkOfADerivative() {
        #expect(!KeyTable.keys.contains { $0.label.contains("′") || $0.label.contains("'") })
    }
}
