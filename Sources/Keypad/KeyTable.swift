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
/// 2×2 of empty cells, which the context row then grows or shrinks.
///
/// The grid's other layers are the letters a to z, the letters A to Z, with
/// a shift between the two, and the functions the engine takes with the
/// constants e, i and ∞, `!`, the comma and the key that starts a function's
/// definition, `f(x) :=`. Each has backspace, next-slot
/// and `EXE` where the digits have them. The template row's pages hold the
/// other templates, three to a page, the power of e and the degree key,
/// which marks the number before the cursor as degrees; the fourth holds
/// the section divider's key, and the last the three functions least used,
/// whose cells the key for a definition takes. After them, on every page, come the key that
/// turns the grid to its functions or back, the one that turns it to its
/// letters or back, and the pages key.
public enum KeyTable {
    public static let keys: [Key] =
        grid + letters("abcdefghijklmnopqrstuvwxyz", .letters)
        + letters("ABCDEFGHIJKLMNOPQRSTUVWXYZ", .capitals, prefix: "capital ") + functions + templates + turns

    /// The number of pages of the template row.
    public static let pageCount = 5

    /// What the power key is drawn on: `x`.
    static let operand = Edit.insert(.name(Name("x")!))

    /// What the key for a definition shows, in the parts it is drawn in:
    /// `g(x) :=` for the function g, and its label, of f, for none.
    static func definition(of function: String?) -> [KeyLabelPart] {
        [
            KeyLabelPart(text: function ?? "f", letter: .name), KeyLabelPart(text: "(", letter: nil),
            KeyLabelPart(text: "x", letter: .name), KeyLabelPart(text: ") :=", letter: nil),
        ]
    }

    private static func edit(_ edit: Edit) -> KeyAction { .edit(edit) }

    private static func key(
        _ label: String, _ name: String, _ place: KeyPlace, _ action: KeyAction, limits: KeyLimits? = nil
    ) -> Key {
        Key(label: label, name: name, place: place, action: action, limits: limits)
    }

    /// A place in a layer of the grid.
    private static func cell(_ row: Int, _ column: Int, _ layer: GridLayer = .digits, width: Int = 1) -> KeyPlace {
        KeyPlace(part: .grid(layer), row: row, column: column, width: width)
    }

    /// A place on a page of the template row.
    private static func page(_ page: Int, _ column: Int) -> KeyPlace {
        KeyPlace(part: .templates(page: page), row: 0, column: column, width: 1)
    }

    /// A place in the template row, on every page, while the grid shows
    /// `layer`.
    private static func besideTemplates(_ column: Int, _ layer: GridLayer) -> KeyPlace {
        KeyPlace(part: .besideTemplates(layer), row: 0, column: column, width: 1)
    }

    private static func digit(_ value: Int, _ row: Int, _ column: Int) -> Key {
        key(String(value), String(value), cell(row, column), edit(.insert(.digit(Digit(value)!))))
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

    /// A layer of `alphabet`, in order, around the keys it keeps where the
    /// digits have them; each letter is called `prefix` and the letter.
    private static func letters(_ alphabet: String, _ layer: GridLayer, prefix: String = "") -> [Key] {
        let shift = cell(4, 0, layer)
        let kept = kept(layer) + [key("⇧", "shift", shift, .keypad(.shift))]
        let free = (0..<30).map { cell($0 / 6, $0 % 6, layer) }.filter { place in !kept.contains { $0.place == place } }
        return kept
            + zip(alphabet, free).map { letter, place in
                key(String(letter), prefix + String(letter), place, edit(.insert(.name(Name(String(letter))!))))
            }
    }

    /// Backspace, next-slot and `EXE` in a layer other than the digits', in
    /// the last column, where the digits have them.
    private static func kept(_ layer: GridLayer) -> [Key] {
        [
            key("⌫", "backspace", cell(1, 5, layer), edit(.backspace)),
            key("→", "next slot", cell(2, 5, layer), .keypad(.nextSlot)),
            key("EXE", "execute", cell(4, 5, layer), .keypad(.execute)),
        ]
    }

    private static func function(_ text: String, _ name: String, _ row: Int, _ column: Int) -> Key {
        function(text, name, cell(row, column, .functions))
    }

    private static func function(_ text: String, _ name: String, _ place: KeyPlace) -> Key {
        key(text, name, place, edit(.insertTemplate(.function(Name(text)!))))
    }

    static let functions: [Key] =
        kept(.functions) + [
            function("sin", "sine", 0, 0), function("cos", "cosine", 0, 1), function("tan", "tangent", 0, 2),
            function("asin", "inverse sine", 0, 3), function("acos", "inverse cosine", 0, 4),
            function("atan", "inverse tangent", 0, 5),
            function("sinh", "hyperbolic sine", 1, 0), function("cosh", "hyperbolic cosine", 1, 1),
            function("tanh", "hyperbolic tangent", 1, 2),
            function("ln", "natural log", 1, 3), function("log", "log", 1, 4),
            function("asinh", "inverse hyperbolic sine", 2, 0), function("acosh", "inverse hyperbolic cosine", 2, 1),
            function("atanh", "inverse hyperbolic tangent", 2, 2), function("exp", "exponential", 2, 3),
            key("!", "factorial", cell(2, 4, .functions), edit(.insert(.factorial))),
            function("cot", "cotangent", 3, 0), function("sec", "secant", 3, 1), function("csc", "cosecant", 3, 2),
            key("e", "the constant e", cell(3, 3, .functions), edit(.insert(.constant(.euler)))),
            key("i", "the imaginary unit i", cell(3, 4, .functions), edit(.insert(.constant(.imaginaryUnit)))),
            key("∞", "infinity", cell(3, 5, .functions), edit(.insert(.constant(.infinity)))),
            function("gamma", "gamma function", 4, 0),
            key("f(x) :=", "define a function", cell(4, 1, .functions, width: 3), .keypad(.defineFunction)),
            key(",", "comma", cell(4, 4, .functions), edit(.insert(.comma))),
        ]

    static let templates: [Key] =
        [
            key(
                "∫", "definite integral", page(0, 0), edit(.insertTemplate(.definiteIntegral)),
                limits: KeyLimits(upper: "b", lower: "a")),
            key("d/d□", "derivative", page(0, 1), edit(.insertTemplate(.derivative))),
            key("eˣ", "e to a power", page(0, 2), edit(.insertPowerOfE)),
            key("lim", "limit", page(1, 0), edit(.insertTemplate(.limit))),
            key("Σ", "sum", page(1, 1), edit(.insertTemplate(.sum))),
            key("[□]", "matrix", page(1, 2), edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!)))),
            key("°", "degrees", page(2, 0), edit(.insert(.degree))),
            key("|□|", "absolute value", page(2, 1), edit(.insertTemplate(.absoluteValue))),
            key("∫", "integral", page(2, 2), edit(.insertTemplate(.integral))),
            key("ⁿ√□", "root", page(3, 0), edit(.insertTemplate(.root))),
            key("Π", "product", page(3, 1), edit(.insertTemplate(.product))),
            key("§", "section divider", page(3, 2), .keypad(.insertDivider)),
            function("erf", "error function", page(4, 0)), function("erfi", "imaginary error function", page(4, 1)),
            function("besselj", "Bessel function", page(4, 2)),
        ] + (0..<pageCount).map { key("⊞", "more templates", page($0, 5), .keypad(.nextPage)) }

    /// The keys that turn the grid, on every page: the one that turned it to
    /// what it shows turns it back.
    static let turns: [Key] = GridLayer.allCases.flatMap { layer in
        let (functions, letters) = (besideTemplates(3, layer), besideTemplates(4, layer))
        return [
            layer == .functions
                ? key("123", "digits", functions, .keypad(.digits))
                : key("sin…", "functions", functions, .keypad(.functions)),
            layer == .letters || layer == .capitals
                ? key("123", "digits", letters, .keypad(.digits))
                : key("abc", "letters", letters, .keypad(.letters)),
        ]
    }
}
