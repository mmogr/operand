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

    /// Each types what it shows. The name is what VoiceOver says.
    @Test func theKeyForFOffersGAndHAndEachTypesWhatItSays() throws {
        let key = try #require(KeyTable.keys.first { $0.label == "f(x)" })
        #expect(key.place.part == .tab(.calculus) && key.place.width == 1 && key.name == "f of x")
        let held = KeyTable.held(on: key)
        #expect(held.map(\.label) == ["g(x)", "h(x)"] && held.map(\.name) == ["g of x", "h of x"])
        #expect(held.map(\.mark) == ["g", "h"])
        for (key, name) in zip([key] + held, ["f", "g", "h"]) {
            guard case .edit(let edit) = key.action else { throw KeyTableError.notAnEdit }
            let edited = try ExpressionTree.empty.applying(
                edit, at: Cursor(slot: .root, offset: 0), ids: IdentitySource())
            #expect(edited.tree.functionHead == nil && edited.tree.root.nodes[...].functionHead?.text == name)
            #expect(edited.cursor == Cursor(slot: .root, offset: 2))
        }
    }

    /// The key and the one it offers type what the two keys of Basic did, and ln what
    /// More's did.
    @Test func theKeyForAPowerOfEOffersEAndLnIsBesideIt() throws {
        let basic = KeypadArrangement.tall.rows(KeypadFace())[1].compactMap(\.key)
        #expect(basic.map(\.action)[1...2] == [.edit(.insertPowerOfE), .edit(.insertTemplate(.function(Name("ln")!)))])
        #expect(basic[2].name == "natural log")
        let held = KeyTable.held(on: basic[1])
        #expect(held.map(\.action) == [.edit(.insert(.constant(.euler)))])
        #expect(held.map(\.name) == ["the constant e"] && held.map(\.mark) == ["e"] && held[0].template == nil)
        #expect(held[0].letter == .constant)
        #expect(!KeyTable.keys.contains { $0.action == .edit(.insertTemplate(.function(Name("exp")!))) })
    }

    @Test func theMatrixKeyInsertsATwoByTwoOfEmptyCells() throws {
        let matrix = try #require(KeyTable.keys.first { $0.name == "matrix" })
        #expect(matrix.action == .edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!))))
        #expect(matrix.place.part == .tab(.calculus))
    }

    /// No operation takes a system yet, so its key would lead nowhere.
    @Test func theBraceIsOnNoKeypadAndItsCellIsEmpty() throws {
        let brace = KeyTable.system
        #expect(!KeyTable.keys.contains(brace) && brace.name == "system of equations")
        #expect(!KeyTable.keys.contains { $0.action == .edit(.insertSystem) })
        for arrangement in KeypadArrangement.allCases {
            let cell = brace.place.cell(in: arrangement)
            let taken = KeyTable.keys.filter { $0.place.part == brace.place.part }
                .contains { $0.place.cell(in: arrangement) == cell }
            #expect(brace.place.part == .tab(.calculus) && !taken, "\(arrangement)")
        }
        // A test of touch adds it, and it is then in its cell.
        let calculus = KeypadArrangement.tall.rows(KeypadFace(tab: .calculus), adding: [brace])
        #expect(calculus[1].last?.key == brace)
        #expect(brace.template?.root.system?.rows.rows == [Slot(), Slot()])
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
        #expect(held.map(\.mark) == held.map(\.label))
        #expect(KeyTable.keys.filter { !KeyTable.held(on: $0).isEmpty }.map(\.label) == ["eˣ", "f(x)", "="])
    }
}

enum KeyTableError: Error {
    case notAnEdit
}
