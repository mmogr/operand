/// One level of a selection's path to the root: a run of one row, a short
/// name for it, such as "numerator", "integral", "term" or "left side", for
/// the breadcrumb that shows where a selection is, and what it means.
public struct SelectionLevel: Hashable, Sendable {
    public let selection: Selection
    public let name: String
    /// The part of what the whole line reads to that this level is, taken
    /// from that one reading, never from reading the run on its own: the
    /// term `3y` of `2x − 3y` means `["mul",-3,"y"]`, as the sum holds it.
    /// `nil` when the line does not read, or when the run is not a unit of
    /// it (a number a sign was folded into, a run of arguments, a run that
    /// is no level). An operation on a selection takes this structure, and
    /// is not offered when it is `nil`.
    public let meaning: Structure?

    init(selection: Selection, name: String, meaning: Structure? = nil) {
        self.selection = selection
        self.name = name
        self.meaning = meaning
    }
}

extension SlotRole {
    /// The slot's name in a breadcrumb.
    var levelName: String {
        switch self {
        case .lowerLimit: "lower limit"
        case .upperLimit: "upper limit"
        case .cell: "entry"
        case .row: "row"
        default: key
        }
    }
}

extension NodeKind {
    /// The node's name in a breadcrumb: a function by its own name, and
    /// anything else by what it is.
    var levelName: String {
        switch self {
        case .digit: "digit"
        case .decimalPoint: "decimal point"
        case .name: "name"
        case .constant: "constant"
        case .plus: "plus"
        case .minus: "minus"
        case .times: "times"
        case .divide: "divide"
        case .equals: "equals"
        case .defines: "defines"
        case .comparison(let comparison): SpokenLanguage.english.text(comparison.phrase)
        case .factorial: "factorial mark"
        case .degree: "degree mark"
        case .comma: "comma"
        case .fraction: "fraction"
        case .power: "power"
        case .root(let index, _): index == nil ? "square root" : "root"
        case .function(let name, _): name.text
        case .absoluteValue: "absolute value"
        case .brackets: "brackets"
        case .integral: "integral"
        case .sum: "sum"
        case .product: "product"
        case .limit: "limit"
        case .derivative: "derivative"
        case .matrix: "matrix"
        case .system: "system"
        }
    }
}
