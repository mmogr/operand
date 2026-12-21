import TestSupport
import Testing

@testable import ExpressionCore

/// A matrix: its bounds, how the encoded form refuses one written wrongly,
/// a matrix at the largest size and nested to the depth bound, and moving
/// through its cells.
struct MatrixTests {
    private let largest = MatrixSize(rows: MatrixCells.maximumRows, columns: MatrixCells.maximumColumns)!

    @Test func aSizeOrCellsOutsideTheBoundsCannotBeMade() {
        #expect(MatrixSize(rows: 1, columns: 1) != nil && MatrixSize(rows: 10, columns: 10) != nil)
        for (rows, columns) in [(0, 1), (1, 0), (11, 1), (1, 11), (-1, 3)] {
            #expect(MatrixSize(rows: rows, columns: columns) == nil, "\(rows) \(columns)")
        }
        #expect(MatrixCells([]) == nil)
        #expect(MatrixCells([[]]) == nil)
        #expect(MatrixCells([[Slot(), Slot()], [Slot()]]) == nil)
        #expect(MatrixCells(Array(repeating: [Slot()], count: 11)) == nil)
        #expect(MatrixCells([[Slot()]])?.size == MatrixSize(rows: 1, columns: 1))
    }

    /// The bytes of a tree whose line is one matrix with these cells, each
    /// empty, in the order given.
    private func bytes(_ keys: [String]) -> [UInt8] {
        let cells = keys.map { ",\"\($0)\":[]" }.joined()
        return Array(#"{"version":1,"root":[{"id":1,"kind":"matrix"\#(cells)}]}"#.utf8)
    }

    private func refusal(_ keys: [String]) -> TreeDecodingError? {
        do {
            _ = try ExpressionTree(encoded: bytes(keys))
            return nil
        } catch {
            return error
        }
    }

    @Test func theReaderRefusesARaggedOrOversizedMatrixByName() {
        #expect(refusal(["cell.0.0", "cell.0.1", "cell.1.0", "cell.1.1"]) == nil)
        #expect(refusal(["cell.0.0", "cell.0.1", "cell.1.0"]) == .missingSlot("cell.1.1", kind: "matrix"))
        #expect(refusal(["cell.0.0", "cell.1.1"]) == .missingSlot("cell.0.1", kind: "matrix"))
        #expect(refusal(["cell.0.1"]) == .missingSlot("cell.0.0", kind: "matrix"))
        #expect(refusal([]) == .missingSlot("cell.0.0", kind: "matrix"))
        #expect(refusal(["cell.0.0", "cell.10.0"]) == .matrixTooLarge)
        #expect(refusal(["cell.0.0", "cell.0.10"]) == .matrixTooLarge)
        #expect(refusal(["cell.0.0", "cell.999999.999999"]) == .matrixTooLarge)
        #expect(refusal(["cell.0.0", "cell.0.0"]) == .notCanonical)
        #expect(refusal(["cell.0.1", "cell.0.0"]) == .notCanonical)
        #expect(refusal(["cell.0.0", "numerator"]) == .unexpectedKey("numerator", place: "matrix"))
    }

    @Test func aMatrixOfTheLargestSizeIsHeldReadWrittenAndSpoken() throws {
        let ids = IdentitySource()
        let cells = try (0..<largest.rows).map { row in
            try (0..<largest.columns).map { Slot([Node(id: try ids.make(), kind: .digit(Digit(($0 + row) % 10)!))]) }
        }
        let tree = try ExpressionTree(root: Slot([Node(id: try ids.make(), kind: .matrix(MatrixCells(cells)!))]))
        #expect(try ExpressionTree(encoded: tree.encoded) == tree)
        let structure = try tree.read()
        #expect(try ExpressionTree(writing: structure, ids: IdentitySource()).read() == structure)
        #expect(tree.spokenForm().hasPrefix("the 10 by 10 matrix, row 1: 0 comma 1 comma 2"))
    }

    @Test func eachCellCountsAgainstTheNodeBound() throws {
        let fits = ExpressionTree.maximumNodes / (1 + largest.rows * largest.columns)
        func matrices(_ count: Int) -> Slot {
            Slot((1...count).map { Node(id: NodeID($0), kind: .matrix(MatrixCells(empty: largest))) })
        }
        let tree = try ExpressionTree(root: matrices(fits))
        #expect(tree.encoded.count <= ExpressionTree.maximumEncodedBytes)
        #expect(try ExpressionTree(encoded: tree.encoded) == tree)
        #expect(throws: Malformation.tooManyNodes) { try ExpressionTree(root: matrices(fits + 1)) }
    }

    /// Matrices of the largest size nested `depth` deep through their last
    /// cell, every other cell holding a digit.
    private func nested(_ depth: Int) throws -> ExpressionTree {
        let ids = IdentitySource()
        var inner = Slot([Node(id: try ids.make(), kind: .name(Name("x")!))])
        for _ in 0..<depth {
            var cells = try (0..<largest.rows).map { _ in
                try (0..<largest.columns).map { _ in Slot([Node(id: try ids.make(), kind: .digit(Digit(1)!))]) }
            }
            cells[largest.rows - 1][largest.columns - 1] = inner
            inner = Slot([Node(id: try ids.make(), kind: .matrix(MatrixCells(cells)!))])
        }
        return ExpressionTree(unchecked: inner)
    }

    @Test func matricesNestedToTheDepthBoundAreReadWrittenAndSpokenOnASmallStack() throws {
        let tree = try nested(ExpressionTree.maximumDepth)
        #expect(tree.malformation == nil)
        #expect(try nested(ExpressionTree.maximumDepth + 1).malformation == .tooDeep)
        #expect(
            SmallStack.run {
                guard let decoded = try? ExpressionTree(encoded: tree.encoded), decoded == tree,
                    let structure = try? tree.read(),
                    let written = try? ExpressionTree(writing: structure, ids: IdentitySource())
                else { return false }
                return (try? written.read()) == structure && !tree.spokenForm().isEmpty
                    && !tree.path(from: Cursor(slot: .root, offset: 0)).isEmpty
            })
    }

    /// A 1×1 matrix holding a row of `count` ones joined by `÷`, which
    /// reads to quotients nested `count` - 1 deep.
    private func quotients(_ count: Int) throws -> ExpressionTree {
        let ids = IdentitySource()
        let row = try (0..<(2 * count - 1)).map {
            Node(id: try ids.make(), kind: $0.isMultiple(of: 2) ? .digit(Digit(1)!) : .divide)
        }
        return try ExpressionTree(root: Slot([Node(id: try ids.make(), kind: .matrix(MatrixCells([[Slot(row)]])!))]))
    }

    @Test func aMatrixsRowsCountAsALevelOfTheStructuresDepth() throws {
        // The structure's bound counts the matrix and its rows as two
        // levels, so reading never gives a structure that cannot be encoded.
        let deepest = try quotients(Structure.maximumDepth - 2).read()
        #expect(throws: Never.self) { try deepest.encoded() }
        #expect(throws: ReadingRefusal.self) { try quotients(Structure.maximumDepth - 1).read() }
    }

    @Test func halfTypedMatricesNestedToTheDepthBoundAreSpokenOnASmallStack() throws {
        let ids = IdentitySource()
        var inner = Slot([Node(id: try ids.make(), kind: .name(Name("x")!))])
        for _ in 0..<ExpressionTree.maximumDepth {
            var cells = MatrixCells(empty: largest).rows
            cells[largest.rows - 1][largest.columns - 1] = inner
            inner = Slot([Node(id: try ids.make(), kind: .matrix(MatrixCells(cells)!))])
        }
        let tree = try ExpressionTree(root: inner)
        #expect((try? tree.read()) == nil)
        #expect(
            SmallStack.run {
                tree.spokenForm().hasPrefix("the 10 by 10 matrix, row 1: empty comma empty")
                    && tree.spokenPlace(of: Cursor(slot: .root, offset: 1)).hasPrefix("after the 10 by 10 matrix")
            })
    }

    @Test func theNextSlotKeyWalksTheCellsARowAtATime() throws {
        var (tree, cursor) = try TreeNotation.place("@mat2x2(|1;2;3;4)")
        var visited: [String] = []
        while let next = tree.moving(cursor, .nextSlot), next != cursor {
            visited.append(TreeNotation.text(tree, cursor: next))
            cursor = next
        }
        #expect(visited.prefix(3) == ["@mat2x2(1;|2;3;4)", "@mat2x2(1;2;|3;4)", "@mat2x2(1;2;3;|4)"])
        _ = tree
    }
}
