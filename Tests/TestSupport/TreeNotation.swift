import ExpressionCore

/// A line of text the tests write a tree in, so a case reads as the maths it
/// holds. A digit, `.`, `+`, `-`, `*`, `/`, `=`, `:=`, `<`, `>`, `≤`, `≥`, `!`, `°` and `,` are one
/// node each, and so is each letter, as a one-letter name; a name of more
/// letters is written in quotes, as `'ab'`. `π`, `ℯ`, `ⅈ` and
/// `∞` are the four constants. A template is `@` and its
/// name, with its slots in brackets, split by `;`, in reading order:
///
///     @frac(x+1;2)   @pow(x;2)   @sqrt(x)   @root(3;x)   @abs(x)   @br(x)
///     @int(x;x)   @int(0;1;x;x)   @sum(k;1;n;k)   @prod(k;1;n;k)
///     @lim(x;0;x)   @diff(x;x)   @mat2x2(a;b;c;d)   @sys(x+y=3;x<y;)
///
/// Any other name after `@` is a function, as `@sin(x)`. A `|` marks a
/// cursor, as in `@frac(1|;2)`. Identities come from one source in reading
/// order, a template before what its slots hold.
public struct TreeNotation {
    private var text: [Character]
    private var position = 0
    private let ids: IdentitySource
    /// The cursor, once the `|` is read and its slot is known.
    private var cursor: Cursor?
    /// The `|` read in a slot of a template still being read, whose role is
    /// not known until all its slots are.
    private var caret: Caret?

    private struct Caret {
        let template: NodeID
        let index: Int
        let offset: Int
    }

    /// The tree `text` writes, with identities from `ids`, and the cursor it
    /// marks, if it marks one.
    public static func read(_ text: String, ids: IdentitySource) throws -> (tree: ExpressionTree, cursor: Cursor?) {
        var reader = TreeNotation(text: Array(text), ids: ids)
        let root = try reader.slot(of: nil, index: 0)
        guard reader.position == reader.text.count else { throw NotationError(text: text, position: reader.position) }
        return (try ExpressionTree(root: root), reader.cursor)
    }

    /// The tree `text` writes, which marks no cursor, with identities from
    /// `ids`.
    public static func tree(_ text: String, ids: IdentitySource = IdentitySource()) throws -> ExpressionTree {
        let (tree, cursor) = try read(text, ids: ids)
        guard cursor == nil else { throw NotationError(text: text, position: 0) }
        return tree
    }

    /// The tree `text` writes and the cursor it marks, with identities
    /// counted from 1.
    public static func place(_ text: String) throws -> (tree: ExpressionTree, cursor: Cursor) {
        let (tree, cursor) = try read(text, ids: IdentitySource())
        guard let cursor else { throw NotationError(text: text, position: text.count) }
        return (tree, cursor)
    }

    /// A slot's row: the line's own when `template` is `nil`, or else the
    /// slot at `index` in that template.
    private mutating func slot(of template: NodeID?, index: Int) throws -> Slot {
        var nodes: [Node] = []
        while position < text.count, text[position] != ";", text[position] != ")" {
            guard text[position] == "|" else {
                nodes.append(try node())
                continue
            }
            guard cursor == nil, caret == nil else { throw NotationError(text: String(text), position: position) }
            if let template {
                caret = Caret(template: template, index: index, offset: nodes.count)
            } else {
                cursor = Cursor(slot: .root, offset: nodes.count)
            }
            position += 1
        }
        return Slot(nodes)
    }

    private mutating func node() throws -> Node {
        let character = text[position]
        position += 1
        let id = try ids.make()
        let atoms: [Character: NodeKind] = [
            ".": .decimalPoint, "+": .plus, "-": .minus, "*": .times, "/": .divide, "=": .equals, "!": .factorial,
            "°": .degree, ",": .comma, "π": .constant(.pi), "ℯ": .constant(.euler), "ⅈ": .constant(.imaginaryUnit),
            "∞": .constant(.infinity), "ℤ": .constant(.wholeNumber),
            "<": .comparison(.less), ">": .comparison(.greater), "≤": .comparison(.lessOrEqual),
            "≥": .comparison(.greaterOrEqual),
        ]
        if let value = character.wholeNumberValue, let digit = Digit(value) {
            return Node(id: id, kind: .digit(digit))
        }
        if let atom = atoms[character] { return Node(id: id, kind: atom) }
        if character == ":", position < text.count, text[position] == "=" {
            position += 1
            return Node(id: id, kind: .defines)
        }
        if character.isLetter, let name = Name(String(character)) { return Node(id: id, kind: .name(name)) }
        if character == "'" {
            let word = String(text[position...].prefix { $0 != "'" })
            position += word.count + 1
            guard let name = Name(word), position <= text.count else {
                throw NotationError(text: String(text), position: position)
            }
            return Node(id: id, kind: .name(name))
        }
        guard character == "@" else { throw NotationError(text: String(text), position: position - 1) }
        var word = String(text[position...].prefix { $0.isLetter })
        position += word.count
        if word == "mat" {
            // A matrix's size follows its name, as `@mat2x3`.
            let size = String(text[position...].prefix { $0.isNumber || $0 == "x" })
            position += size.count
            word += size
        }
        let kind = try template(word, slots: try slots(of: id))
        if let caret, caret.template == id {
            cursor = Cursor(slot: .slot(kind.slots[caret.index].role, template: id), offset: caret.offset)
            self.caret = nil
        }
        return Node(id: id, kind: kind)
    }

    private mutating func slots(of template: NodeID) throws -> [Slot] {
        guard position < text.count, text[position] == "(" else {
            throw NotationError(text: String(text), position: position)
        }
        var slots: [Slot] = []
        repeat {
            position += 1
            slots.append(try slot(of: template, index: slots.count))
        } while position < text.count && text[position] == ";"
        guard position < text.count, text[position] == ")" else {
            throw NotationError(text: String(text), position: position)
        }
        position += 1
        return slots
    }

    /// Each template, by its name and the count of its slots.
    private static let templates: [String: @Sendable ([Slot]) -> NodeKind] = [
        "frac2": { .fraction(numerator: $0[0], denominator: $0[1]) },
        "pow2": { .power(base: $0[0], exponent: $0[1]) },
        "sqrt1": { .root(index: nil, radicand: $0[0]) },
        "root2": { .root(index: $0[0], radicand: $0[1]) },
        "abs1": { .absoluteValue($0[0]) },
        "br1": { .brackets($0[0]) },
        "sum4": { .sum(variable: $0[0], lowerLimit: $0[1], upperLimit: $0[2], body: $0[3]) },
        "prod4": { .product(variable: $0[0], lowerLimit: $0[1], upperLimit: $0[2], body: $0[3]) },
        "lim3": { .limit(variable: $0[0], target: $0[1], body: $0[2]) },
        "diff2": { .derivative(variable: $0[0], body: $0[1]) },
        "int2": { .integral(limits: nil, integrand: $0[0], variable: $0[1]) },
        "int4": {
            .integral(limits: IntegralLimits(lower: $0[0], upper: $0[1]), integrand: $0[2], variable: $0[3])
        },
    ]

    private func template(_ word: String, slots: [Slot]) throws -> NodeKind {
        if let template = Self.templates[word + String(slots.count)] { return template(slots) }
        if word.hasPrefix("mat"),
            case let counts = word.dropFirst(3).split(separator: "x").compactMap({ Int($0) }),
            counts.count == 2, slots.count == counts[0] * counts[1],
            let cells = MatrixCells(
                (0..<counts[0]).map { row in Array(slots[row * counts[1]..<(row + 1) * counts[1]]) })
        {
            return .matrix(cells)
        }
        if word == "sys", let rows = SystemRows(slots) { return .system(rows) }
        guard let name = Name(word), slots.count == 1, !Self.templates.keys.contains(where: { $0.dropLast() == word })
        else { throw NotationError(text: String(text), position: position) }
        return .function(name, argument: slots[0])
    }
}

/// Text the notation does not read, and where.
public struct NotationError: Error, CustomStringConvertible {
    let text: String
    let position: Int

    public init(text: String, position: Int) {
        self.text = text
        self.position = position
    }

    public var description: String { "the notation does not read \(text) at character \(position)" }
}
