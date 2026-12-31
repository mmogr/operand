import ExpressionCore

/// TeX's four styles, which set a slot's size and its spacing. A line is
/// set in display style. A fraction's parts are one style smaller, and a
/// script two or more, down to script-of-a-script, which is the floor: so
/// the parts of a fraction on the line are the line's size, and a fraction
/// in a fraction, or a script, is smaller.
enum Style: Hashable {
    case display
    case text
    case script
    case scriptScript

    /// The size, as a fraction of the line's font size.
    func size(_ constants: MathConstants) -> Double {
        switch self {
        case .display, .text: 1
        case .script: constants.scriptScale
        case .scriptScript: constants.scriptScriptScale
        }
    }

    /// Whether the spacing TeX keeps out of scripts is left out.
    var isScript: Bool { self == .script || self == .scriptScript }

    /// The style of a fraction's numerator and denominator.
    var fractionPart: Style {
        switch self {
        case .display: .text
        case .text: .script
        case .script, .scriptScript: .scriptScript
        }
    }

    /// The style of a script: an exponent, or a big operator's limit.
    var superscript: Style {
        switch self {
        case .display, .text: .script
        case .script, .scriptScript: .scriptScript
        }
    }

    /// The style of the slot of `role` in a template of `kind` set in this
    /// style.
    func slot(_ role: SlotRole, of kind: NodeKind) -> Style {
        switch kind {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .comparison,
            .factorial,
            .degree, .comma, .function, .absoluteValue, .brackets:
            self
        case .fraction: fractionPart
        case .power: role == .exponent ? superscript : self
        case .root: role == .index ? .scriptScript : self
        case .integral: role == .lowerLimit || role == .upperLimit ? superscript : self
        case .sum, .product, .limit: role == .body ? self : superscript
        case .derivative: role == .body ? self : fractionPart
        case .matrix, .system: self == .display ? .text : self
        }
    }
}
