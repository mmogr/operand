import ExpressionCore
import Testing

@testable import Keypad

/// The key table holds no two keys in one cell and no key without an action
/// that does something.
struct KeyTableTests {
    @Test func noTwoKeysShareACell() {
        for arrangement in KeypadArrangement.allCases {
            var taken: [String: String] = [:]
            for key in KeyTable.keys {
                for column in key.place.columns(in: arrangement) {
                    let cell = "\(arrangement) \(key.place.part) \(key.place.cell(in: arrangement).row) \(column)"
                    #expect(taken[cell] == nil, "\(key.label) and \(taken[cell] ?? "") in \(cell)")
                    taken[cell] = key.label
                }
                #expect(key.place.columns(in: arrangement).upperBound <= arrangement.columns, "\(key.label)")
            }
        }
    }

    @Test func everyKeysEditDoesSomethingAtTheStartOfALine() throws {
        let line = try ExpressionTree(root: Slot())
        let start = Cursor(slot: .root, offset: 0)
        for key in KeyTable.keys {
            #expect(!key.label.isEmpty && !key.name.isEmpty)
            guard case .edit(let edit) = key.action else { continue }
            let edited = try line.applying(edit, at: start, ids: IdentitySource())
            if edit == .backspace {
                #expect(edited.effect == .nothingBefore)
            } else {
                #expect(edited.effect == .changed && !edited.tree.root.nodes.isEmpty, "\(key.label)")
            }
        }
        let actions = Set(KeyTable.keys.compactMap { if case .keypad(let action) = $0.action { action } else { nil } })
        #expect(actions == Set(KeypadAction.allCases))
    }

    @Test func theKeyForADefinitionShowsTheFunctionItWouldDefine() throws {
        let key = try #require(KeyTable.keys.first { $0.action == .keypad(.defineFunction) })
        #expect(KeyTable.definition(of: nil).map(\.text).joined() == key.label)
        #expect(KeyTable.definition(of: "g").map(\.text).joined() == "g(x) :=")
    }

    @Test func theMatrixKeyInsertsATwoByTwoOfEmptyCells() throws {
        let matrix = try #require(KeyTable.keys.first { $0.name == "matrix" })
        #expect(matrix.action == .edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!))))
        #expect(matrix.place.part == .tab(.calculus))
    }

    @Test func thePowerKeyTakesTheOperandBeforeTheCursor() throws {
        let power = try #require(KeyTable.keys.first { $0.name == "power" })
        let line = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .digit(Digit(1)!)), Node(id: NodeID(2), kind: .digit(Digit(2)!))]))
        guard case .edit(let edit) = power.action else { throw KeyTableError.notAnEdit }
        let edited = try line.applying(edit, at: Cursor(slot: .root, offset: 2), ids: IdentitySource(after: line))
        #expect(edited.tree.root.nodes.count == 1)
        #expect(edited.tree.slot(edited.cursor.slot)?.nodes.isEmpty == true)
    }

    @Test func theDegreeKeyMarksTheNumberBeforeTheCursor() throws {
        let degrees = try #require(KeyTable.keys.first { $0.name == "degrees" })
        #expect(degrees.label == "°")
        let line = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .digit(Digit(3)!)), Node(id: NodeID(2), kind: .digit(Digit(0)!))]))
        guard case .edit(let edit) = degrees.action else { throw KeyTableError.notAnEdit }
        let edited = try line.applying(edit, at: Cursor(slot: .root, offset: 2), ids: IdentitySource(after: line))
        #expect(try edited.tree.read() == .operation(.degrees, [.whole(WholeNumber(digits: "30")!)]))
    }

    /// The name is what VoiceOver says.
    @Test func equalsOffersEachInequalitysKeyAndItTypesTheSignItsNameSays() throws {
        let equals = try #require(KeyTable.keys.first { $0.action == .edit(.insert(.equals)) })
        let held = KeyTable.held(on: equals)
        #expect(held.map(\.action) == Comparison.allCases.map { .edit(.insert(.comparison($0))) })
        #expect(held.map(\.label) == ["<", ">", "≤", "≥"])
        #expect(
            held.map(\.name) == [
                "is less than", "is greater than", "is less than or equal to", "is greater than or equal to",
            ])
        #expect(KeyTable.keys.filter { !KeyTable.held(on: $0).isEmpty } == [equals])
    }
}

enum KeyTableError: Error {
    case notAnEdit
}
