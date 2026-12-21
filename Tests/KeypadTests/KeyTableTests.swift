import ExpressionCore
import Testing

@testable import Keypad

/// The key table holds no two keys in one cell, no key without an action
/// that does something, and a key for every template.
struct KeyTableTests {
    @Test func noTwoKeysShareACell() {
        var taken: [String: String] = [:]
        for key in KeyTable.keys {
            for column in key.place.columns {
                let cell = "\(key.place.part) \(key.place.row) \(column)"
                #expect(taken[cell] == nil, "\(key.label) and \(taken[cell] ?? "") in \(cell)")
                taken[cell] = key.label
            }
            #expect(key.place.columns.upperBound <= 6, "\(key.label)")
        }
        #expect((0..<5).allSatisfy { row in (0..<6).allSatisfy { taken["grid \(row) \($0)"] != nil } })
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

    // Each kind of template, by name, with no `default`, so a new kind must
    // have a key before this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    static func kind(_ template: Template) -> String {
        switch template {
        case .fraction: "fraction"
        case .power: "power"
        case .squareRoot: "square root"
        case .root: "root"
        case .function: "function"
        case .absoluteValue: "absolute value"
        case .brackets: "brackets"
        case .integral: "integral"
        case .definiteIntegral: "definite integral"
        case .sum: "sum"
        case .product: "product"
        case .limit: "limit"
        case .derivative: "derivative"
        case .matrix: "matrix"
        }
    }

    @Test func everyTemplateHasAKey() {
        let kinds = Set(
            KeyTable.keys.compactMap { key -> String? in
                switch key.action {
                case .edit(.insertTemplate(let template)), .edit(.insertTemplateOverOperand(let template)):
                    Self.kind(template)
                default: nil
                }
            })
        let every: [Template] = [
            .fraction, .power, .squareRoot, .root, .function(Name("sin")!), .absoluteValue, .brackets, .integral,
            .definiteIntegral, .sum, .product, .limit, .derivative, .matrix(MatrixSize(rows: 2, columns: 2)!),
        ]
        #expect(Set(every.map(Self.kind)) == kinds)
    }

    @Test func theMatrixKeyInsertsATwoByTwoOfEmptyCells() throws {
        let matrix = try #require(KeyTable.keys.first { $0.name == "matrix" })
        #expect(matrix.action == .edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!))))
        #expect(matrix.place.part == .templates(page: 0))
    }

    @Test func theFirstLayerHoldsTheKeysTheSpecNames() {
        let grid = KeyTable.keys.filter { $0.place.part == .grid }.map(\.action)
        let named: [KeyAction] =
            (0...9).map { .edit(.insert(.digit(Digit($0)!))) } + [
                .edit(.insert(.plus)), .edit(.insert(.minus)), .edit(.insert(.times)), .edit(.insert(.divide)),
                .edit(.insertTemplate(.fraction)), .edit(.insertTemplateOverOperand(.power)),
                .edit(.insertTemplate(.squareRoot)), .edit(.insert(.constant(.pi))), .edit(.insert(.name(Name("x")!))),
                .edit(.insert(.name(Name("y")!))), .edit(.insert(.equals)), .edit(.insert(.defines)),
                .keypad(.nextSlot), .keypad(.answer), .edit(.backspace), .keypad(.execute),
            ]
        #expect(named.allSatisfy(grid.contains))
        let pages = Set(KeyTable.keys.compactMap { if case .templates(let page) = $0.place.part { page } else { nil } })
        #expect(pages == Set(0..<KeyTable.pageCount))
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

    /// The degree key is on the template row's third page, beside the
    /// trigonometric functions, and marks the number before the cursor.
    @Test func theDegreeKeyMarksTheNumberBeforeTheCursor() throws {
        let degrees = try #require(KeyTable.keys.first { $0.name == "degrees" })
        #expect(degrees.label == "°")
        #expect(degrees.place == KeyPlace(part: .templates(page: 2), row: 0, column: 4, width: 1))
        let line = try ExpressionTree(
            root: Slot([Node(id: NodeID(1), kind: .digit(Digit(3)!)), Node(id: NodeID(2), kind: .digit(Digit(0)!))]))
        guard case .edit(let edit) = degrees.action else { throw KeyTableError.notAnEdit }
        let edited = try line.applying(edit, at: Cursor(slot: .root, offset: 2), ids: IdentitySource(after: line))
        #expect(try edited.tree.read() == .operation(.degrees, [.whole(WholeNumber(digits: "30")!)]))
    }

    /// The section divider's key is on the template row's last page.
    @Test func theDividerKeyIsOnTheLastPage() throws {
        let divider = try #require(KeyTable.keys.first { $0.action == .keypad(.insertDivider) })
        #expect(divider.name == "section divider" && divider.label == "§")
        #expect(divider.place.part == .templates(page: KeyTable.pageCount - 1))
    }
}

enum KeyTableError: Error {
    case notAnEdit
}
