import ExpressionCore
import Keypad
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A system is typed with the key of the brace, which is on no keypad yet, and with
/// backspace and the tools, each one step to undo.
@MainActor struct SystemSessionTests {
    private static let brace = KeyTable.system.action

    private static func typed(_ names: [String]) throws -> Session {
        let session = Session(engine: ScriptedEngine())
        for name in names { session.press(name == "{" ? brace : try LineTests.key(name)) }
        return session
    }

    private static func meaning(_ session: Session) throws -> Structure { try session.lines[0].expression.read() }

    @Test func aSystemOfTwoIsTypedFromAnEmptyLineAndFromARelation() throws {
        let system = try SessionTests.structure(#"["system",["eq","x",1],["le",["lt",0,"y"],3]]"#)
        let second = ["0", "is less than", "y", "is less than or equal to", "3"]
        let first = ["x", "equals", "1"]
        #expect(try Self.meaning(Self.typed(["{"] + first + ["next slot"] + second)) == system)
        #expect(try Self.meaning(Self.typed(first + ["{"] + second)) == system)
        #expect(try Self.typed(["{"] + first + ["next slot"] + second).lines[0].state == .asTyped)
    }

    /// Dim, it changes nothing at all: not the line, the caret, what is selected or
    /// the steps to undo.
    @Test func theKeyIsDimWhereItWouldDoNothingAndAPressThenChangesNothing() throws {
        let row = ["x", "equals", "1", "{"]
        let full = Array(repeating: row, count: 9).flatMap(\.self) + ["x"]
        let lines: [([String], Bool)] = [
            ([], true), (["x", "equals"], true), (["x"], false), (["a", "defined as", "5"], false), (full, false),
            (["f of x", "equals", "x"], false), (["x", "equals", "y", "equals", "3"], false),
        ]
        for (names, isOffered) in lines {
            let session = try Self.typed(names)
            #expect(session.carriesOut(Self.brace) == isOffered, "\(names)")
            guard !isOffered else { continue }
            try SessionTests.selectAll(session)
            let before = (session.history, session.editor.cursor, session.editor.selection)
            #expect(!session.carriesOut(Self.brace), "\(names)")
            session.press(Self.brace)
            #expect(session.history == before.0 && session.editor.cursor == before.1, "\(names)")
            #expect(session.editor.selection == before.2 && before.2 != nil, "\(names)")
        }
        let system = try Self.typed(["{", "x"])
        system.press(try LineTests.key("next slot"))
        system.press(try LineTests.key("next slot"))
        #expect(system.editor.cursor.slot == .root && !system.carriesOut(Self.brace), "After the brace")
    }

    /// `f(x) = x²` says that it defines f, and the lines below use that, so it is not
    /// taken into a row, where it would say something else. Once f is defined above
    /// it is an equation, and is.
    @Test func aLineThatDefinesAFunctionIsNoRowAndAnEquationOfItsValueIs() throws {
        let define = ["f of x", "equals", "x"]
        let session = try Self.typed(define + ["execute"] + define)
        #expect(session.lines[1].sentence == "equation" && session.carriesOut(Self.brace))
        session.press(Self.brace)
        #expect(session.lines[1].expression.root.system != nil)
        session.tap(session.lines[0].id, at: Cursor(slot: .root, offset: 0))
        #expect(session.lines[0].sentence == "defines f" && !session.carriesOut(Self.brace))
    }

    /// With its brace gone a row is a line, and says what a line that is typed so does.
    @Test func aRowLeftAloneThatStartsAsAFunctionDoesDefinesIt() throws {
        let session = try Self.typed(["{", "f of x", "equals", "x", "next slot", "backspace"])
        #expect(session.lines[0].expression.root.system == nil && session.lines[0].sentence == "defines f")
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 4))
        #expect(session.editor.tree == session.lines[0].expression)
    }

    @Test func nothingIsPutInPlaceOfANameAsASystem() throws {
        let session = try SessionTests.typed(["x", "plus", "1"])
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Substitute for x" }))
        #expect(session.replacing != nil && !session.carriesOut(Self.brace))
        session.press(Self.brace)
        #expect(session.editor.tree == .empty)
    }

    @Test func theToolsAddAndRemoveARowAndSayWhatTheyDo() throws {
        let session = try Self.typed(["{", "x", "equals", "1"])
        #expect(session.editor.offersTools && !session.editor.showsMatrixEdits)
        session.openTools()
        func names() -> [String] { session.tools(plot: {}, showExample: { _ in }).map(\.text) }
        #expect(names() == ["Add row", "Select line"])
        session.apply(.addRow)
        #expect(names() == ["Add row", "Remove row", "Select line"])
        #expect(session.editor.spokenPlace == "in row 2 of 3, empty")
        session.apply(.removeRow)
        #expect(session.editor.spokenPlace == "in row 2 of 2, empty" && names() == ["Add row", "Select line"])
        #expect(session.editor.tree.spokenForm().hasPrefix("System of 2 equations. Row 1 of 2: x equals 1."))
        session.undo()
        #expect(session.editor.spokenPlace == "in row 2 of 3, empty")
    }
}
