import Editor
import ExpressionCore
import Keypad
import MathLayout
import Testing

@testable import AppUI

/// A line typed on the keypad: keys edit and move through `ExpressionCore`,
/// and a tap at a caret puts the cursor at its place.
struct LineTests {
    /// The action of the key named `name` in the table.
    static func key(_ name: String) throws -> KeyAction {
        try #require(KeyTable.keys.first { $0.name == name }).action
    }

    /// The line after pressing the keys named, in turn.
    static func typed(_ names: [String]) throws -> Line {
        var line = Line()
        for name in names { line.press(try key(name)) }
        return line
    }

    @Test func oneThenPlusThenAFractionOfTwoOverThreeIsTyped() throws {
        let line = try Self.typed(["1", "plus", "fraction", "2", "next slot", "3"])
        let nodes = line.tree.root.nodes
        #expect(nodes.count == 3)
        guard case .fraction(let numerator, let denominator) = nodes[2].kind else {
            Issue.record("no fraction")
            return
        }
        #expect(numerator.nodes.map(\.kind) == [.digit(Digit(2)!)])
        #expect(denominator.nodes.map(\.kind) == [.digit(Digit(3)!)])
        #expect(line.cursor == Cursor(slot: .slot(.denominator, template: nodes[2].id), offset: 1))
        let leaving = try Self.typed(["1", "plus", "fraction", "2", "next slot", "3", "next slot"])
        #expect(leaving.cursor == Cursor(slot: .root, offset: 3))
    }

    @Test func theCloseBracketsKeyLeavesTheBrackets() throws {
        let line = try Self.typed(["brackets", "x", "close brackets", "plus"])
        #expect(line.tree.root.nodes.count == 2)
        #expect(line.cursor == Cursor(slot: .root, offset: 2))
    }

    @Test func backspaceAtTheStartDoesNothing() throws {
        let line = try Self.typed(["backspace"])
        #expect(line.tree == .empty && line.cursor == Cursor(slot: .root, offset: 0))
    }

    @Test func answerIsNotCarriedOutYet() throws {
        let line = try Self.typed(["7", "answer", "execute"])
        #expect(line.tree.root.nodes.count == 1)
        #expect(!Line.carriesOut(.keypad(.answer)))
        let others = KeyTable.keys.map(\.action).filter { $0 != .keypad(.answer) }
        #expect(others.allSatisfy(Line.carriesOut))
    }

    @Test func aLineOpenedForEditingHasItsCaretWhereItWasTappedOrAtItsEnd() throws {
        let typed = try Self.typed(["1", "plus", "fraction", "2", "next slot", "3"])
        let start = Cursor(slot: .root, offset: 0)
        #expect(Line(editing: typed.tree, at: start).cursor == start)
        #expect(Line(editing: typed.tree).cursor == typed.tree.places.last)
        #expect(Line(editing: typed.tree, at: Cursor(slot: .root, offset: 99)).cursor == typed.tree.places.last)
        var opened = Line(editing: typed.tree, face: KeypadFace(tab: .letters))
        #expect(opened.face == KeypadFace(tab: .letters) && opened.selection == nil)
        opened.press(try Self.key("4"))
        #expect(opened.tree.root.nodes.count == 4 && opened.cursor == opened.tree.places.last)
    }

    @Test func aTapAtACaretPutsTheCursorAtItsPlace() throws {
        let font = try #require(MathFont.stixTwo)
        var line = try Self.typed(["1", "plus", "fraction", "x", "next slot", "2", "next slot", "power", "3"])
        let layout = MathLayout.Layout(line.tree, metrics: font.metrics)
        for place in line.tree.places {
            let caret = try #require(layout.caret(at: place))
            line.tap(layout.cursor(nearest: Point(across: caret.across, down: (caret.top + caret.bottom) / 2)))
            #expect(line.cursor == place && line.selection == nil)
        }
        line.tap(Cursor(slot: .root, offset: 99))
        #expect(line.cursor == line.tree.places.last)
    }

    @MainActor @Test func theLinesSizeFollowsTheWidthBetweenItsBounds() {
        #expect(WorksheetView.lineSize(width: 200) == 22)
        #expect(WorksheetView.lineSize(width: 350) == 25)
        let closed = WorksheetView.lineSize(width: 382)
        #expect(abs(closed - 27.29) < 0.01)
        // iPhone Duo opened: beside the graph, upright and on its side.
        for width in [433.5, 669, 867, 1_000] { #expect(WorksheetView.lineSize(width: width) == closed) }
    }
}
