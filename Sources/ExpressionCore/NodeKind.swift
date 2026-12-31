/// What a node is, with what it holds.
///
/// One case per kind, each carrying exactly the slots its kind has, so a
/// fraction cannot be made with three slots or an integral with one limit.
/// Every function that treats each kind switches over this enum or over
/// `KindTag` with no `default`, so a kind added here is a compile error in
/// each of them until it is handled.
///
/// The first group are the things typed in a row. The tree holds one minus
/// whether it subtracts or negates, and holds `equals`, `defines` (`:=`)
/// and `comparison` as nodes of the row like any operator: what each means follows from
/// where it stands, which is a reading of the row (`ExpressionTree.read()`).
public enum NodeKind: Hashable, Sendable {
    case digit(Digit)
    case decimalPoint
    case name(Name)
    case constant(Constant)
    case plus
    case minus
    case times
    case divide
    case equals
    case defines
    /// `<`, `>`, `≤` or `≥`. Two of them in one row that point one way make a
    /// chain (`Chain`), which is no kind of its own.
    case comparison(Comparison)
    /// The factorial mark, `!`, after what it applies to.
    case factorial
    /// The degree mark, `°`, after the number it marks as an angle in
    /// degrees.
    case degree
    /// The comma between the items of a list, as in `(1, 2)`.
    case comma

    case fraction(numerator: Slot, denominator: Slot)
    case power(base: Slot, exponent: Slot)
    /// A square root when `index` is `nil`.
    case root(index: Slot?, radicand: Slot)
    /// A named function applied to its argument, such as `sin(x)`.
    case function(Name, argument: Slot)
    case absoluteValue(Slot)
    case brackets(Slot)
    /// An indefinite integral when `limits` is `nil`.
    case integral(limits: IntegralLimits?, integrand: Slot, variable: Slot)
    case sum(variable: Slot, lowerLimit: Slot, upperLimit: Slot, body: Slot)
    case product(variable: Slot, lowerLimit: Slot, upperLimit: Slot, body: Slot)
    case limit(variable: Slot, target: Slot, body: Slot)
    case derivative(variable: Slot, body: Slot)
    /// A matrix of cells in rows and columns, drawn in square brackets.
    case matrix(MatrixCells)
    /// The equations, inequalities and chains of a system, a row each, drawn
    /// one below another after a brace: all of them hold at once.
    case system(SystemRows)
}
