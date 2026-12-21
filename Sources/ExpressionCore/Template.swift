/// A template a key inserts, with every slot it has empty. A slot a kind may
/// leave out is present or absent by the template chosen: a square root or
/// a root with an index, an integral or a definite integral.
public enum Template: Hashable, Sendable {
    case fraction
    case power
    case squareRoot
    /// A root with an empty index.
    case root
    case function(Name)
    case absoluteValue
    case brackets
    case integral
    /// An integral with empty limits.
    case definiteIntegral
    case sum
    case product
    case limit
    case derivative
    /// A matrix of this size with every cell empty.
    case matrix(MatrixSize)

    /// The kind of node the template is, with each of its slots empty.
    var emptyKind: NodeKind {
        switch self {
        case .fraction: .fraction(numerator: Slot(), denominator: Slot())
        case .power: .power(base: Slot(), exponent: Slot())
        case .squareRoot: .root(index: nil, radicand: Slot())
        case .root: .root(index: Slot(), radicand: Slot())
        case .function(let name): .function(name, argument: Slot())
        case .absoluteValue: .absoluteValue(Slot())
        case .brackets: .brackets(Slot())
        case .integral: .integral(limits: nil, integrand: Slot(), variable: Slot())
        case .definiteIntegral:
            .integral(limits: IntegralLimits(lower: Slot(), upper: Slot()), integrand: Slot(), variable: Slot())
        case .sum: .sum(variable: Slot(), lowerLimit: Slot(), upperLimit: Slot(), body: Slot())
        case .product: .product(variable: Slot(), lowerLimit: Slot(), upperLimit: Slot(), body: Slot())
        case .limit: .limit(variable: Slot(), target: Slot(), body: Slot())
        case .derivative: .derivative(variable: Slot(), body: Slot())
        case .matrix(let size): .matrix(MatrixCells(empty: size))
        }
    }
}
