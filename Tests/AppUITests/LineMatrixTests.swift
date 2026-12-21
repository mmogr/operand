import ExpressionCore
import TestSupport
import Testing

@testable import AppUI

/// A matrix is built by touch: the matrix key gives a 2×2, the context row
/// offers the edits that fit, and a 3×3 is built and filled with keys.
struct LineMatrixTests {
    @Test func aThreeByThreeIsBuiltByTouchAndFilledCellByCell() throws {
        var line = try LineTests.typed(["matrix"])
        #expect(line.matrixEdits == [.addRow, .addColumn, .removeRow, .removeColumn])
        line.apply(.addRow)
        line.apply(.addColumn)
        guard case .matrix(let cells) = line.tree.root.nodes.first?.kind else {
            Issue.record("no matrix")
            return
        }
        #expect(cells.size == MatrixSize(rows: 3, columns: 3))
        line.tap(try #require(line.tree.places.first { $0 != Cursor(slot: .root, offset: 0) }))
        for digit in 1...9 {
            line.press(try LineTests.key(String(digit)))
            line.press(try LineTests.key("next slot"))
        }
        #expect(line.cursor == Cursor(slot: .root, offset: 1))
        #expect(line.matrixEdits.isEmpty)
        let read = try line.tree.read()
        let numbers = (1...9).map { Structure.whole(WholeNumber(digits: String($0))!) }
        #expect(read == .matrix([Array(numbers[0..<3]), Array(numbers[3..<6]), Array(numbers[6..<9])]))
    }

    @Test func aSelectionHidesTheMatrixEditsAndOneNotOfferedIsNotMade() throws {
        var line = try LineTests.typed(["matrix", "1"])
        line.tap(line.cursor)
        #expect(line.selection != nil && line.matrixEdits.isEmpty)
        let before = line.tree
        line.apply(.addRow)
        #expect(line.tree == before)
    }

    @MainActor @Test func aMatrixEditIsAChangeToTheWorksheetsLine() throws {
        let session = Session(engine: ScriptedEngine())
        session.press(try LineTests.key("matrix"))
        session.apply(.addRow)
        guard case .matrix(let cells) = session.lines[0].expression.root.nodes.first?.kind else {
            Issue.record("no matrix in the worksheet's line")
            return
        }
        #expect(cells.size == MatrixSize(rows: 3, columns: 2))
        #expect(session.editor.tree == session.lines[0].expression)
        session.undo()
        #expect(session.editor.tree == session.lines[0].expression)
        guard case .matrix(let before) = session.lines[0].expression.root.nodes.first?.kind else {
            Issue.record("no matrix after the undo")
            return
        }
        #expect(before.size == MatrixSize(rows: 2, columns: 2))
    }
}
