/// Which of its template's slots a slot is. A template has at most one slot
/// of each role, so a template's identity and a role name one slot.
///
/// A role is either named, for a template whose slots are fixed, or a cell
/// of a grid or a row of a system, for a template whose slots grow and shrink.
/// `key` is the slot's key in the encoded form: a named role's name,
/// `cell.<row>.<column>` or `row.<row>`, counting from 0. No two collide, since
/// no name contains a dot, so a kind with cells or rows adds keys of its own
/// without changing the key of any named slot.
public enum SlotRole: Hashable, Sendable {
    case numerator
    case denominator
    case base
    case exponent
    /// A root's index, as the 3 of a cube root.
    case index
    case radicand
    case argument
    /// What an absolute value or a pair of brackets holds.
    case contents
    case lowerLimit
    case upperLimit
    case integrand
    /// The variable an integral, a sum, a product, a limit or a derivative
    /// is taken over.
    case variable
    /// The value a limit's variable approaches.
    case target
    /// What a sum adds, a product multiplies, a limit approaches the limit
    /// of, or a derivative differentiates.
    case body
    /// The slot in this row and column of a grid, each counted from 0.
    case cell(row: Int, column: Int)
    /// This row of a system, counted from 0.
    case row(Int)

    /// Every named role.
    static let named: [SlotRole] = [
        .numerator, .denominator, .base, .exponent, .index, .radicand, .argument, .contents, .lowerLimit,
        .upperLimit, .integrand, .variable, .target, .body,
    ]

    /// The slot's key in the encoded form.
    public var key: String {
        switch self {
        case .numerator: "numerator"
        case .denominator: "denominator"
        case .base: "base"
        case .exponent: "exponent"
        case .index: "index"
        case .radicand: "radicand"
        case .argument: "argument"
        case .contents: "contents"
        case .lowerLimit: "lowerLimit"
        case .upperLimit: "upperLimit"
        case .integrand: "integrand"
        case .variable: "variable"
        case .target: "target"
        case .body: "body"
        case .cell(let row, let column): "cell.\(row).\(column)"
        case .row(let row): "row.\(row)"
        }
    }

    /// The role whose key is `key`, or `nil` if none has it. A cell's row
    /// and column, and a system's row, are written one way only: a whole number from 0, with no
    /// sign and no leading zero.
    public init?(key: String) {
        if let named = Self.named.first(where: { $0.key == key }) {
            self = named
            return
        }
        let parts = key.split(separator: ".", omittingEmptySubsequences: false)
        if parts.count == 2, parts[0] == "row", let row = Self.count(parts[1]) {
            self = .row(row)
            return
        }
        guard parts.count == 3, parts[0] == "cell", let row = Self.count(parts[1]), let column = Self.count(parts[2])
        else { return nil }
        self = .cell(row: row, column: column)
    }

    /// A row or a column written as `key` writes it, or `nil`.
    private static func count(_ text: Substring) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ ("0"..."9").contains($0) }), text == "0" || text.first != "0"
        else { return nil }
        return Int(text)
    }
}
