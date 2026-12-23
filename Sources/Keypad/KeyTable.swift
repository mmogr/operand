import ExpressionCore

/// Every key of the keypad, its place and its action: the one table the
/// keypad view and the context row draw from.
///
/// The digits, the four operations, `x`, `y`, `=`, `:=`, backspace, next-slot,
/// the decimal point, `ans` and `EXE` stay where they are under every tab but
/// the letters', and each tab has the two rows above them (`KeypadTab`). The
/// letters take the place of all but the last row, a to z with θ, and A to Z
/// with Θ once the shift between the two is pressed, and keep backspace and
/// next-slot where the digits have them.
///
/// The power key is the one key that takes the operand before the cursor into
/// its template (`Edit.insertTemplateOverOperand`), so `x` then power gives `x`
/// to a power; every other template key inserts its template empty, or wraps
/// the selection; the matrix key's template is a 2×2 of empty cells, which the
/// context row then grows or shrinks. The degree key marks the number before
/// the cursor as degrees, and `f(x) :=` starts a function's definition. The
/// signs of an inequality are offered by a press held on `=`.
public enum KeyTable {
    public static let keys: [Key] =
        basic + calculus + trigonometry + more + digits
        + letters("abcdefghijklmnopqrstuvθwxyz", .letters)
        + letters("ABCDEFGHIJKLMNOPQRSTUVΘWXYZ", .capitals, prefix: "capital ") + last + inequalities

    /// The keys a press held on `key` offers, from the left.
    static func held(on key: Key) -> [Key] {
        keys.filter { $0.place.part == .held(key.action) }.sorted { $0.place.column < $1.place.column }
    }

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

    private static func cell(_ part: KeyPlace.Part, _ row: Int, _ column: Int, width: Int = 1) -> KeyPlace {
        KeyPlace(part: part, row: row, column: column, width: width)
    }

    private static func digit(_ value: Int, _ row: Int, _ column: Int) -> Key {
        key(String(value), String(value), cell(.digits, row, column), edit(.insert(.digit(Digit(value)!))))
    }

    private static func function(
        _ text: String, _ name: String, _ tab: KeypadTab, _ row: Int, _ column: Int, width: Int = 1
    ) -> Key {
        key(text, name, cell(.tab(tab), row, column, width: width), edit(.insertTemplate(.function(Name(text)!))))
    }

    static let basic: [Key] = [
        key("□/□", "fraction", cell(.tab(.basic), 0, 0), edit(.insertTemplate(.fraction))),
        key("x□", "power", cell(.tab(.basic), 0, 1), edit(.insertTemplateOverOperand(.power))),
        key("√□", "square root", cell(.tab(.basic), 0, 2), edit(.insertTemplate(.squareRoot))),
        key("ⁿ√□", "root", cell(.tab(.basic), 0, 3), edit(.insertTemplate(.root))),
        key("(", "brackets", cell(.tab(.basic), 0, 4), edit(.insertTemplate(.brackets))),
        key(")", "close brackets", cell(.tab(.basic), 0, 5), .keypad(.leaveBrackets)),
        key("|□|", "absolute value", cell(.tab(.basic), 1, 0), edit(.insertTemplate(.absoluteValue))),
        key("eˣ", "e to a power", cell(.tab(.basic), 1, 1), edit(.insertPowerOfE)),
        key("π", "pi", cell(.tab(.basic), 1, 2), edit(.insert(.constant(.pi)))),
        key("e", "the constant e", cell(.tab(.basic), 1, 3), edit(.insert(.constant(.euler)))),
        key("°", "degrees", cell(.tab(.basic), 1, 4), edit(.insert(.degree))),
        key(",", "comma", cell(.tab(.basic), 1, 5), edit(.insert(.comma))),
    ]

    static let calculus: [Key] = [
        key(
            "∫", "definite integral", cell(.tab(.calculus), 0, 0), edit(.insertTemplate(.definiteIntegral)),
            limits: KeyLimits(upper: "b", lower: "a")),
        key("∫", "integral", cell(.tab(.calculus), 0, 1), edit(.insertTemplate(.integral))),
        key("d/d□", "derivative", cell(.tab(.calculus), 0, 2), edit(.insertTemplate(.derivative))),
        key("lim", "limit", cell(.tab(.calculus), 0, 3), edit(.insertTemplate(.limit))),
        key("Σ", "sum", cell(.tab(.calculus), 0, 4), edit(.insertTemplate(.sum))),
        key("Π", "product", cell(.tab(.calculus), 0, 5), edit(.insertTemplate(.product))),
        key(
            "[□]", "matrix", cell(.tab(.calculus), 1, 0),
            edit(.insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!)))),
        key("∞", "infinity", cell(.tab(.calculus), 1, 1), edit(.insert(.constant(.infinity)))),
        key("i", "the imaginary unit i", cell(.tab(.calculus), 1, 2), edit(.insert(.constant(.imaginaryUnit)))),
        key("!", "factorial", cell(.tab(.calculus), 1, 3), edit(.insert(.factorial))),
        key("f(x) :=", "define a function", cell(.tab(.calculus), 1, 4, width: 2), .keypad(.defineFunction)),
    ]

    static let trigonometry: [Key] = [
        function("sin", "sine", .trigonometry, 0, 0), function("cos", "cosine", .trigonometry, 0, 1),
        function("tan", "tangent", .trigonometry, 0, 2), function("asin", "inverse sine", .trigonometry, 0, 3),
        function("acos", "inverse cosine", .trigonometry, 0, 4),
        function("atan", "inverse tangent", .trigonometry, 0, 5),
        function("sinh", "hyperbolic sine", .trigonometry, 1, 0),
        function("cosh", "hyperbolic cosine", .trigonometry, 1, 1),
        function("tanh", "hyperbolic tangent", .trigonometry, 1, 2),
        function("asinh", "inverse hyperbolic sine", .trigonometry, 1, 3),
        function("acosh", "inverse hyperbolic cosine", .trigonometry, 1, 4),
        function("atanh", "inverse hyperbolic tangent", .trigonometry, 1, 5),
    ]

    static let more: [Key] = [
        function("ln", "natural log", .more, 0, 0), function("log", "log", .more, 0, 1),
        function("exp", "exponential", .more, 0, 2), function("cot", "cotangent", .more, 0, 3),
        function("sec", "secant", .more, 0, 4), function("csc", "cosecant", .more, 0, 5),
        function("gamma", "gamma function", .more, 1, 0), function("erf", "error function", .more, 1, 1),
        function("erfi", "imaginary error function", .more, 1, 2),
        function("besselj", "Bessel function", .more, 1, 3, width: 2),
        key("§", "section divider", cell(.tab(.more), 1, 5), .keypad(.insertDivider)),
    ]

    static let digits: [Key] =
        erasing(.digits) + [
            digit(7, 2, 0), digit(8, 2, 1), digit(9, 2, 2),
            key("÷", "divide", cell(.digits, 2, 3), edit(.insert(.divide))),
            key("x", "x", cell(.digits, 2, 4), edit(.insert(.name(Name("x")!)))),
            digit(4, 3, 0), digit(5, 3, 1), digit(6, 3, 2),
            key("×", "times", cell(.digits, 3, 3), edit(.insert(.times))),
            key("y", "y", cell(.digits, 3, 4), edit(.insert(.name(Name("y")!)))),
            digit(1, 4, 0), digit(2, 4, 1), digit(3, 4, 2),
            key("−", "minus", cell(.digits, 4, 3), edit(.insert(.minus))),
            key("=", "equals", cell(.digits, 4, 4), edit(.insert(.equals))),
            key(":=", "defined as", cell(.digits, 4, 5), edit(.insert(.defines))),
        ]

    static let last: [Key] = [
        key("0", "0", cell(.last, 5, 0), edit(.insert(.digit(Digit(0)!)))),
        key(".", "point", cell(.last, 5, 1), edit(.insert(.decimalPoint))),
        key("ans", "answer", cell(.last, 5, 2), .keypad(.answer)),
        key("+", "plus", cell(.last, 5, 3), edit(.insert(.plus))),
        key("EXE", "execute", cell(.last, 5, 4, width: 2), .keypad(.execute)),
    ]

    /// What a press held on backspace does, as VoiceOver says it.
    static let emptyingTheLine = "Empty the line"

    static let inequalities: [Key] = [
        comparison(.less, "is less than", 0), comparison(.greater, "is greater than", 1),
        comparison(.lessOrEqual, "is less than or equal to", 2),
        comparison(.greaterOrEqual, "is greater than or equal to", 3),
    ]

    private static func comparison(_ sign: Comparison, _ name: String, _ column: Int) -> Key {
        key(sign.sign, name, cell(.held(edit(.insert(.equals))), 0, column), edit(.insert(.comparison(sign))))
    }

    /// Backspace and next-slot, in the same places in the digits and the
    /// letters.
    private static func erasing(_ part: KeyPlace.Part) -> [Key] {
        [
            key("⌫", "backspace", cell(part, 2, 5), edit(.backspace)),
            key("→", "next slot", cell(part, 3, 5), .keypad(.nextSlot)),
        ]
    }

    /// The letters of `alphabet`, in order, in the places the keys beside them
    /// leave; each letter is called `prefix` and the letter, and θ by its name.
    private static func letters(_ alphabet: String, _ part: KeyPlace.Part, prefix: String = "") -> [Key] {
        let beside = erasing(part) + [key("⇧", "shift", cell(part, 4, 0), .keypad(.shift))]
        let free = (0..<30).map { cell(part, $0 / 6, $0 % 6) }.filter { place in !beside.contains { $0.place == place }
        }
        return beside
            + zip(alphabet, free).map { letter, place in
                let name = "θΘ".contains(letter) ? "theta" : String(letter)
                return key(String(letter), prefix + name, place, edit(.insert(.name(Name(String(letter))!))))
            }
    }
}

extension KeypadTab {
    /// What the tab shows.
    public var label: String {
        switch self {
        case .basic: "Basic"
        case .calculus: "Calc"
        case .trigonometry: "Trig"
        case .more: "More"
        case .letters: "abc"
        }
    }

    /// What the tab is called aloud, for its accessibility label.
    public var name: String {
        switch self {
        case .basic: "Basic"
        case .calculus: "Calculus"
        case .trigonometry: "Trigonometry"
        case .more: "More"
        case .letters: "Letters"
        }
    }
}
