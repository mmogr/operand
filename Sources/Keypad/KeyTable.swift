import ExpressionCore

/// Every key of the keypad, its place and its action: the one table the
/// keypad view and the context row draw from.
///
/// The grid's first layer holds what the spec names: the digits and the
/// four operations, fraction, power, root, π, `x`, `y`, `=`, `:=`,
/// next-slot, `ans`, backspace and `EXE`, with the decimal point and the
/// brackets. The power key is the one key that takes the operand before
/// the cursor into its template (`Edit.insertTemplateOverOperand`), so `x`
/// then power gives `x` to a power; every other template key inserts its
/// template empty, or wraps the selection; the matrix key's template is a
/// 2×2 of empty cells, which the context row then grows or shrinks. The
/// template row's pages hold
/// the other templates and the degree key, which marks the number before
/// the cursor as degrees; its last page holds the section divider's key;
/// and its last column is the pages key.
public enum KeyTable {
    public static let keys: [Key] = grid + templates

    /// The number of pages of the template row.
    public static let pageCount = 4

    private static func edit(_ edit: Edit) -> KeyAction { .edit(edit) }

    private static func key(
        _ label: String, _ name: String, _ place: KeyPlace, _ action: KeyAction, limits: KeyLimits? = nil
    ) -> Key {
        Key(label: label, name: name, place: place, action: action, limits: limits)
    }

    /// A place in the grid.
    private static func cell(_ row: Int, _ column: Int, width: Int = 1) -> KeyPlace {
        KeyPlace(part: .grid, row: row, column: column, width: width)
    }

    /// A place on a page of the template row.
    private static func page(_ page: Int, _ column: Int) -> KeyPlace {
        KeyPlace(part: .templates(page: page), row: 0, column: column, width: 1)
    }

    private static func digit(_ value: Int, _ row: Int, _ column: Int) -> Key {
        key(String(value), String(value), cell(row, column), edit(.insert(.digit(Digit(value)!))))
    }

    private static func function(_ text: String, _ place: KeyPlace) -> Key {
        key(text, text, place, edit(.insertTemplate(.function(Name(text)!))))
    }

    static let grid: [Key] = [
        key("□/□", "fraction", cell(0, 0), edit(.insertTemplate(.fraction))),
        key("x□", "power", cell(0, 1), edit(.insertTemplateOverOperand(.power))),
        key("√□", "square root", cell(0, 2), edit(.insertTemplate(.squareRoot))),
        key("π", "pi", cell(0, 3), edit(.insert(.constant(.pi)))),
        key("(", "brackets", cell(0, 4), edit(.insertTemplate(.brackets))),
        key(")", "close brackets", cell(0, 5), .keypad(.leaveBrackets)),
        digit(7, 1, 0), digit(8, 1, 1), digit(9, 1, 2),
        key("÷", "divide", cell(1, 3), edit(.insert(.divide))),
        key("x", "x", cell(1, 4), edit(.insert(.name(Name("x")!)))),
        key("⌫", "backspace", cell(1, 5), edit(.backspace)),
        digit(4, 2, 0), digit(5, 2, 1), digit(6, 2, 2),
        key("×", "times", cell(2, 3), edit(.insert(.times))),
        key("y", "y", cell(2, 4), edit(.insert(.name(Name("y")!)))),
        key("→", "next slot", cell(2, 5), .keypad(.nextSlot)),
        digit(1, 3, 0), digit(2, 3, 1), digit(3, 3, 2),
        key("−", "minus", cell(3, 3), edit(.insert(.minus))),
        key("=", "equals", cell(3, 4), edit(.insert(.equals))),
        key(":=", "defined as", cell(3, 5), edit(.insert(.defines))),
        digit(0, 4, 0),
        key(".", "point", cell(4, 1), edit(.insert(.decimalPoint))),
        key("ans", "answer", cell(4, 2), .keypad(.answer)),
        key("+", "plus", cell(4, 3), edit(.insert(.plus))),
        key("EXE", "execute", cell(4, 4, width: 2), .keypad(.execute)),
    ]

    static let templates: [Key] =
        [
            key("d/d□", "derivative", page(0, 0), edit(.insertTemplate(.derivative))),
            key(
                "∫", "definite integral", page(0, 1), edit(.insertTemplate(.definiteIntegral)),
                limits: KeyLimits(upper: "b", lower: "a")),
            key("Σ", "sum", page(0, 2), edit(.insertTemplate(.sum))),
            key("lim", "limit", page(0, 3), edit(.insertTemplate(.limit))),
            key("[□]", "matrix", page(0, 4), edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!)))),
            key("∫", "integral", page(1, 0), edit(.insertTemplate(.integral))),
            key("Π", "product", page(1, 1), edit(.insertTemplate(.product))),
            key("|□|", "absolute value", page(1, 2), edit(.insertTemplate(.absoluteValue))),
            key("ⁿ√□", "root", page(1, 3), edit(.insertTemplate(.root))),
            function("sin", page(1, 4)),
            function("cos", page(2, 0)), function("tan", page(2, 1)), function("ln", page(2, 2)),
            function("log", page(2, 3)),
            key("°", "degrees", page(2, 4), edit(.insert(.degree))),
            key("§", "section divider", page(3, 0), .keypad(.insertDivider)),
        ] + (0..<pageCount).map { key("⊞", "more templates", page($0, 5), .keypad(.nextPage)) }
}
