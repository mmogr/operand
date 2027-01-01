import ExpressionCore

/// Every key of the keypad, its place and its action: the one table the
/// keypad view draws from.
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
/// tools beside the line then grow or shrink. The degree key marks the number
/// before the cursor as degrees, and `f(x)` types what it says, or puts f around
/// the selection. A press held on `f(x)` offers g and h, one held on `=` the signs
/// of an inequality, and one held on `eˣ` the constant e. No key types `exp`, as
/// `eˣ` is what it is.
public enum KeyTable {
    public static let keys: [Key] =
        basic + calculus + trigonometry + more + digits
        + letters("abcdefghijklmnopqrstuvwxyz", theta: "θ", .letters)
        + letters("ABCDEFGHIJKLMNOPQRSTUVWXYZ", theta: "Θ", .capitals, prefix: "capital ") + last + inequalities + calls
        + [euler]

    /// The brace, which puts in a system and adds its rows. No keypad has it until an
    /// operation takes a system, as it would lead nowhere: its cell, the last of
    /// Calc's, is empty.
    public static let system = key(
        "{", "system of equations", cell(.tab(.calculus), 1, 5), edit(.insertSystem))

    /// The keys that offer others while they are held.
    public static let holding = keys.filter { !held(on: $0).isEmpty }

    /// The keys a press held on `key` offers, from the left.
    public static func held(on key: Key) -> [Key] {
        keys.filter { $0.place.part == .held(key.action) }.sorted { $0.place.tall.column < $1.place.tall.column }
    }

    /// What the power key is drawn on: `x`.
    static let operand = Edit.insert(.name(Name("x")!))

    private static func edit(_ edit: Edit) -> KeyAction { .edit(edit) }

    private static func key(
        _ label: String, _ name: String, _ place: KeyPlace, _ action: KeyAction, limits: KeyLimits? = nil
    ) -> Key {
        Key(label: label, name: name, place: place, action: action, limits: limits)
    }

    /// The place at `row` and `column` of the tall arrangement, and where that
    /// is in the wide one: a tab's two rows of six are read on into four of
    /// three, and the digits' rows are beside them. What a held key offers is
    /// in one row over it in both.
    private static func cell(_ part: KeyPlace.Part, _ row: Int, _ column: Int, width: Int = 1) -> KeyPlace {
        let index = row * 6 + column
        let tall = KeyCell(row: row, column: column)
        let wide =
            switch part {
            case .tab: KeyCell(row: index / 3, column: index % 3)
            case .held: tall
            default: KeyCell(row: row - 2, column: column + 3)
            }
        return KeyPlace(part: part, width: width, tall: tall, wide: wide)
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
        function("ln", "natural log", .basic, 1, 2),
        key("π", "pi", cell(.tab(.basic), 1, 3), edit(.insert(.constant(.pi)))),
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
        call("f", cell(.tab(.calculus), 1, 4)),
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
        function("log", "log", .more, 0, 0), function("cot", "cotangent", .more, 0, 1),
        function("sec", "secant", .more, 0, 2), function("csc", "cosecant", .more, 0, 3),
        function("gamma", "gamma function", .more, 0, 4), function("erf", "error function", .more, 0, 5),
        function("erfi", "imaginary error function", .more, 1, 0),
        function("besselj", "Bessel function", .more, 1, 1, width: 2),
        key("§", "section divider", cell(.tab(.more), 1, 3), .keypad(.insertDivider)),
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

    /// The other two names a function has first, over the key for f.
    static let calls: [Key] = ["g", "h"].enumerated().map { column, name in
        call(name, cell(.held(call("f", cell(.tab(.calculus), 1, 4)).action), 0, column))
    }

    /// The constant e alone, over the key for a power of it.
    static let euler = key(
        "e", "the constant e", cell(.held(edit(.insertPowerOfE)), 0, 0), edit(.insert(.constant(.euler))))

    private static func call(_ name: String, _ place: KeyPlace) -> Key {
        key("\(name)(x)", "\(name) of x", place, edit(.insertCall(Name(name)!, argument: Name("x")!)))
    }

    /// Backspace and next-slot, in the same places in the digits and the
    /// letters.
    private static func erasing(_ part: KeyPlace.Part) -> [Key] {
        [
            key("⌫", "backspace", cell(part, 2, 5), edit(.backspace)),
            key("→", "next slot", cell(part, 3, 5), .keypad(.nextSlot)),
        ]
    }

    /// The letters of `alphabet`, in order, in the cells the keys beside them
    /// leave: backspace and next-slot, and shift with `theta` to its right at
    /// the start of the last row that has letters. Each letter is called
    /// `prefix` and the letter.
    private static func letters(
        _ alphabet: String, theta: String, _ part: KeyPlace.Part, prefix: String = ""
    ) -> [Key] {
        func place(_ tall: KeyCell, _ wide: KeyCell) -> KeyPlace {
            KeyPlace(part: part, width: 1, tall: tall, wide: wide)
        }
        func letter(_ letter: String, called name: String, _ place: KeyPlace) -> Key {
            key(letter, prefix + name, place, edit(.insert(.name(Name(letter)!))))
        }
        let beside =
            erasing(part) + [
                key("⇧", "shift", place(KeyCell(row: 4, column: 0), KeyCell(row: 3, column: 0)), .keypad(.shift)),
                letter(theta, called: "theta", place(KeyCell(row: 4, column: 1), KeyCell(row: 3, column: 1))),
            ]
        func free(_ columns: Int, _ arrangement: KeypadArrangement) -> [KeyCell] {
            let taken = beside.map { $0.place.cell(in: arrangement) }
            return (0..<30).map { KeyCell(row: $0 / columns, column: $0 % columns) }.filter { !taken.contains($0) }
        }
        return beside
            + zip(alphabet, zip(free(6, .tall), free(9, .wide))).map { name, cells in
                letter(String(name), called: String(name), place(cells.0, cells.1))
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
        case .more: "More functions"
        case .letters: "Letters"
        }
    }
}
