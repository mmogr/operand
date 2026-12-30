/// The tokens of one row: a number made of a run of digit and decimal-point
/// nodes, and one token for each other node. Each keeps the run of the row
/// it came from, so a refusal can say where.
struct RowToken {
    enum Kind {
        case number(Structure)
        case name(Name)
        case constant(Constant)
        case template(Node)
        case plus
        case minus
        case times
        case divide
        case equals
        case defines
        case comparison(Comparison)
        case factorial
        case degree
        case comma
    }

    let kind: Kind
    let range: Range<Int>

    /// Whether the token is an operand by itself: a number, a name, a
    /// constant or a template.
    var isPrimary: Bool {
        switch kind {
        case .number, .name, .constant, .template: true
        case .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree, .comma: false
        }
    }

    /// The tokens of `row`, in `slot`, or the refusal of a malformed number.
    /// A number is the longest run of digits and decimal points, the same
    /// run `ExpressionTree.operand(before:)` takes, with at most one point
    /// and a digit on at least one side of it. A whole part of two or more
    /// digits that starts with 0 is refused (`leadingZero`), and so is a
    /// system, which is the whole of a line and never one thing in a row.
    static func tokens(of row: [Node], in slot: SlotReference) throws(ReadingRefusal) -> [RowToken] {
        var tokens: [RowToken] = []
        var index = 0
        while index < row.count {
            var end = index
            var digits = ""
            var point: Int?
            while end < row.count {
                if case .digit(let digit) = row[end].kind {
                    digits += String(digit.value)
                } else if case .decimalPoint = row[end].kind, point == nil {
                    point = digits.count
                } else if case .decimalPoint = row[end].kind {
                    while end < row.count, row[end].kind.isPartOfANumber { end += 1 }
                    throw ReadingRefusal(.malformedNumber, Selection(slot: slot, range: index..<end))
                } else {
                    break
                }
                end += 1
            }
            if end > index {
                guard let whole = WholeNumber(digits: digits.isEmpty ? "" : digits) else {
                    throw ReadingRefusal(.malformedNumber, Selection(slot: slot, range: index..<end))
                }
                if (point ?? digits.count) > 1, digits.first == "0" {
                    throw ReadingRefusal(.leadingZero, Selection(slot: slot, range: index..<end))
                }
                let number = point.map { Structure.decimal(whole, scale: digits.count - $0) } ?? .whole(whole)
                tokens.append(RowToken(kind: .number(number), range: index..<end))
                index = end
                continue
            }
            if case .system = row[index].kind {
                throw ReadingRefusal(.systemNotWhole, Selection(slot: slot, range: index..<index + 1))
            }
            tokens.append(RowToken(kind: kind(of: row[index]), range: index..<index + 1))
            index += 1
        }
        return tokens
    }

    // One case per kind, with no `default`, so a new kind is a token before
    // this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private static func kind(of node: Node) -> Kind {
        switch node.kind {
        case .name(let name): .name(name)
        case .constant(let constant): .constant(constant)
        case .plus: .plus
        case .minus: .minus
        case .times: .times
        case .divide: .divide
        case .equals: .equals
        case .defines: .defines
        case .comparison(let comparison): .comparison(comparison)
        case .factorial: .factorial
        case .degree: .degree
        case .comma: .comma
        case .digit, .decimalPoint, .fraction, .power, .root, .function, .absoluteValue, .brackets, .integral, .sum,
            .product, .limit, .derivative, .matrix, .system:
            .template(node)
        }
    }
}

extension NodeKind {
    /// A digit or a decimal point: a node of a number.
    var isPartOfANumber: Bool {
        switch self {
        case .digit, .decimalPoint: true
        default: false
        }
    }
}
