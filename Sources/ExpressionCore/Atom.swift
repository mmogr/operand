/// What a key inserts that has no slots: a digit, a decimal point, a name, a
/// constant, an operator, a relation, a factorial mark, a degree mark or a comma. A type of its own, so
/// a key table cannot name a template where an atom goes.
public enum Atom: Hashable, Sendable {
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
    case comparison(Comparison)
    case factorial
    case degree
    case comma

    /// The kind of node the atom is.
    var kind: NodeKind {
        switch self {
        case .digit(let digit): .digit(digit)
        case .decimalPoint: .decimalPoint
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
        }
    }
}
