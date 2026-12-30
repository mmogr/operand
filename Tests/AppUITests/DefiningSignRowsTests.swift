import Editor
import Keypad
import SwiftUI
import Testing

@testable import AppUI
@testable import Worksheet

/// "defines f" and "equation" in the rows of a screen 375 points wide, the
/// narrowest there is: beside a line or beneath it and never over it, as
/// VoiceOver finds them. At the largest text size it is a test of touch, as the
/// Mac has one size.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct DefiningSignRowsTests {
    private static let head = ["f", "brackets", "x", "close brackets", "equals"]
    /// As wide as the row.
    private static let long =
        Array(repeating: ["x", "power", "2", "next slot", "plus"], count: 5).flatMap(\.self) + ["1"]

    /// `f(x) = x²`, `f(3)`, `f(x) = 4` and an equation too long for its words to
    /// be beside it.
    private static func opened() async throws -> (Session, WaitingRowsTests.Screen) {
        let session = try SessionTests.typed(
            head + ["x", "power", "2", "execute", "f", "brackets", "3", "execute"] + head + ["4", "execute"] + head
                + long)
        await session.settle()
        return (session, WaitingRowsTests.Screen(session, width: 375))
    }

    /// Where the words are, which VoiceOver on a Mac reads as a text's value.
    private static func frames(_ screen: WaitingRowsTests.Screen, _ words: String) -> [CGRect] {
        screen.texts(words).compactMap { $0.accessibilityFrame?() }
    }

    @Test func theWordsAreBesideALineOrBeneathItAndNotOverIt() async throws {
        let (session, screen) = try await Self.opened()
        #expect(session.lines.map { session.said(of: $0) } == ["defines f", "9", "equation", "equation"])
        let spoken = session.lines.prefix(3).map { $0.expression.spokenForm() }
        #expect(spoken[0] == "f of x is defined as x squared")
        #expect(spoken[1...] == ["f open bracket 3 close bracket", "f open bracket x close bracket equals 4"])
        // Each has the room of a selection's outline around its maths.
        let outset = ExpressionView.outset(fontSize: WorksheetView.lineSize(width: 375)) + 1
        let lines = try await screen.places(of: 4).map { $0.insetBy(dx: outset, dy: outset) }
        let words = Self.frames(screen, "defines f") + Self.frames(screen, "equation").sorted { $0.maxY > $1.maxY }
        try #require(words.count == 3)
        for (word, line) in zip(words, [lines[0], lines[2], lines[3]]) {
            #expect(lines.allSatisfy { !$0.intersects(word) }, "\(word) is over the maths")
            #expect(screen.window.frame.contains(word) && (word.maxY < line.minY || word.minX > line.maxX))
        }
        // On the screen, up is more. The first two are beside their lines.
        #expect(abs(words[0].midY - lines[0].midY) < 2 && abs(words[1].midY - lines[2].midY) < 2)
        #expect(words[2].maxY < lines[3].minY)
    }

    /// Whichever line the keypad edits, each is where it was.
    @Test func noLineChangesHeightAsItIsEdited() async throws {
        let (session, screen) = try await Self.opened()
        let before = try await screen.places(of: 4)
        for line in session.lines {
            session.tap(line.id, at: try #require(line.expression.places.last))
            #expect(session.editing == line.id)
            #expect(try await screen.places(of: 4) == before)
        }
    }

    /// Solve is offered on the line that says "equation" and not on the one that
    /// says "defines f", and the words stay as the tools come.
    @Test func solveIsOfferedWhereTheLineSaysItIsAnEquation() async throws {
        let (session, screen) = try await Self.opened()
        for (index, solves) in [(0, false), (2, true)] {
            session.tap(session.lines[index].id, at: try #require(session.lines[index].expression.places.last))
            try SessionTests.selectAll(session)
            #expect(session.offers.map(\.badge).contains("Solve for x") == solves)
            _ = try await screen.places(of: 4)
            #expect(screen.texts("defines f").count == 1 && screen.texts("equation").count == 2)
        }
    }

    /// Undo takes the sign and its words away in one step, and Redo gives both back.
    @Test func undoTakesTheSignAndItsWordsAway() throws {
        let session = try SessionTests.typed(Self.head + ["4"])
        #expect(session.said(of: session.lines[0]) == "defines f")
        session.undo()
        session.undo()
        #expect(session.lines[0].expression.spokenForm() == "f open bracket x close bracket")
        #expect(session.said(of: session.lines[0])?.hasPrefix("This name before brackets") == true)
        session.redo()
        session.redo()
        #expect(session.said(of: session.lines[0]) == "defines f")
    }

    /// Help's example says what the line it is of says, and its words name the key
    /// as it is labelled.
    @Test func helpSaysWhatTheLineSays() throws {
        let line = try SessionTests.typed(Self.head + ["x", "power", "2"]).lines[0]
        #expect(try line.expression.read() == FunctionExampleView.definition)
        #expect(line.sentence == FunctionExampleView.definitionSays)
        let key = try #require(KeyTable.keys.first { $0.name == "define a function" })
        #expect(FunctionExampleView.words.contains("the key \(key.label)."))
    }
}
