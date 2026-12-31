/// A node's kind taken apart: its tag, what it holds that is not a slot, and
/// its slots in reading order. Reading order is the order a person says the
/// slots in: "the integral from 0 to 1 of x squared, d x" gives the lower
/// limit, the upper limit, the integrand and the variable.
///
/// `NodeKind.parts` and `NodeKind.init(_:)` are the one place each kind's
/// slots are listed. Whatever visits a kind's slots goes through them, so
/// nothing can disagree about which slots a kind has or their order.
struct NodeParts {
    var tag: KindTag
    var payload: Payload
    var slots: [(role: SlotRole, slot: Slot)]

    /// What a node holds that is not a slot.
    enum Payload: Equatable {
        case nothing
        case digit(Digit)
        case name(Name)
        case constant(Constant)
    }
}

extension NodeKind {
    /// The node's slots in reading order, each with its role. A slot a
    /// template has left out is not listed.
    public var slots: [(role: SlotRole, slot: Slot)] { parts.slots }

    var parts: NodeParts {
        switch self {
        case .digit(let digit): NodeParts(tag: .digit, payload: .digit(digit), slots: [])
        case .decimalPoint: NodeParts(tag: .decimalPoint, payload: .nothing, slots: [])
        case .name(let name): NodeParts(tag: .name, payload: .name(name), slots: [])
        case .constant(let constant): NodeParts(tag: .constant, payload: .constant(constant), slots: [])
        case .plus: NodeParts(tag: .plus, payload: .nothing, slots: [])
        case .minus: NodeParts(tag: .minus, payload: .nothing, slots: [])
        case .times: NodeParts(tag: .times, payload: .nothing, slots: [])
        case .divide: NodeParts(tag: .divide, payload: .nothing, slots: [])
        case .equals: NodeParts(tag: .equals, payload: .nothing, slots: [])
        case .defines: NodeParts(tag: .defines, payload: .nothing, slots: [])
        case .comparison(let comparison): NodeParts(tag: comparison.tag, payload: .nothing, slots: [])
        case .factorial: NodeParts(tag: .factorial, payload: .nothing, slots: [])
        case .degree: NodeParts(tag: .degree, payload: .nothing, slots: [])
        case .comma: NodeParts(tag: .comma, payload: .nothing, slots: [])
        case .fraction(let numerator, let denominator):
            NodeParts(tag: .fraction, payload: .nothing, slots: [(.numerator, numerator), (.denominator, denominator)])
        case .power(let base, let exponent):
            NodeParts(tag: .power, payload: .nothing, slots: [(.base, base), (.exponent, exponent)])
        case .root(let index, let radicand):
            NodeParts(
                tag: .root, payload: .nothing, slots: (index.map { [(.index, $0)] } ?? []) + [(.radicand, radicand)])
        case .function(let name, let argument):
            NodeParts(tag: .function, payload: .name(name), slots: [(.argument, argument)])
        case .absoluteValue(let contents):
            NodeParts(tag: .absoluteValue, payload: .nothing, slots: [(.contents, contents)])
        case .brackets(let contents): NodeParts(tag: .brackets, payload: .nothing, slots: [(.contents, contents)])
        case .integral(let limits, let integrand, let variable):
            NodeParts(
                tag: .integral, payload: .nothing,
                slots: (limits.map { [(.lowerLimit, $0.lower), (.upperLimit, $0.upper)] } ?? [])
                    + [(.integrand, integrand), (.variable, variable)])
        case .sum(let variable, let lower, let upper, let body):
            NodeParts(
                tag: .sum, payload: .nothing,
                slots: [(.variable, variable), (.lowerLimit, lower), (.upperLimit, upper), (.body, body)])
        case .product(let variable, let lower, let upper, let body):
            NodeParts(
                tag: .product, payload: .nothing,
                slots: [(.variable, variable), (.lowerLimit, lower), (.upperLimit, upper), (.body, body)])
        case .limit(let variable, let target, let body):
            NodeParts(tag: .limit, payload: .nothing, slots: [(.variable, variable), (.target, target), (.body, body)])
        case .derivative(let variable, let body):
            NodeParts(tag: .derivative, payload: .nothing, slots: [(.variable, variable), (.body, body)])
        case .matrix(let cells): NodeParts(tag: .matrix, payload: .nothing, slots: cells.slots)
        case .system(let rows): NodeParts(tag: .system, payload: .nothing, slots: rows.slots)
        }
    }

    /// The kind `parts` describe, or a refusal saying why there is none: a
    /// slot the kind needs is missing, the kind has no slot of a role given,
    /// an integral has one limit, or the payload is not the kind's.
    ///
    /// The lint's complexity is the count of kinds: one case each, with no
    /// `default`, is what makes a new kind a compile error here.
    init(_ parts: NodeParts) throws(TreeDecodingError) {  // swiftlint:disable:this cyclomatic_complexity
        var slots = SlotTake(parts.slots, tag: parts.tag)
        switch parts.tag {
        case .digit: self = .digit(try parts.digit())
        case .decimalPoint: self = .decimalPoint
        case .name: self = .name(try parts.name())
        case .constant: self = .constant(try parts.constant())
        case .plus: self = .plus
        case .minus: self = .minus
        case .times: self = .times
        case .divide: self = .divide
        case .equals: self = .equals
        case .defines: self = .defines
        case .less: self = .comparison(.less)
        case .greater: self = .comparison(.greater)
        case .lessOrEqual: self = .comparison(.lessOrEqual)
        case .greaterOrEqual: self = .comparison(.greaterOrEqual)
        case .factorial: self = .factorial
        case .degree: self = .degree
        case .comma: self = .comma
        case .fraction:
            self = .fraction(numerator: try slots.required(.numerator), denominator: try slots.required(.denominator))
        case .power: self = .power(base: try slots.required(.base), exponent: try slots.required(.exponent))
        case .root: self = .root(index: slots.optional(.index), radicand: try slots.required(.radicand))
        case .function: self = .function(try parts.name(), argument: try slots.required(.argument))
        case .absoluteValue: self = .absoluteValue(try slots.required(.contents))
        case .brackets: self = .brackets(try slots.required(.contents))
        case .integral:
            self = .integral(
                limits: try slots.limits(), integrand: try slots.required(.integrand),
                variable: try slots.required(.variable))
        case .sum:
            self = .sum(
                variable: try slots.required(.variable), lowerLimit: try slots.required(.lowerLimit),
                upperLimit: try slots.required(.upperLimit), body: try slots.required(.body))
        case .product:
            self = .product(
                variable: try slots.required(.variable), lowerLimit: try slots.required(.lowerLimit),
                upperLimit: try slots.required(.upperLimit), body: try slots.required(.body))
        case .limit:
            self = .limit(
                variable: try slots.required(.variable), target: try slots.required(.target),
                body: try slots.required(.body))
        case .derivative:
            self = .derivative(variable: try slots.required(.variable), body: try slots.required(.body))
        case .matrix: self = .matrix(try slots.cells())
        case .system: self = .system(try slots.rows())
        }
        try slots.finish()
        guard self.parts.payload == parts.payload else { throw .payloadNotOfKind(parts.tag.rawValue) }
    }
}

extension NodeParts {
    fileprivate func digit() throws(TreeDecodingError) -> Digit {
        guard case .digit(let digit) = payload else { throw .payloadNotOfKind(tag.rawValue) }
        return digit
    }

    fileprivate func constant() throws(TreeDecodingError) -> Constant {
        guard case .constant(let constant) = payload else { throw .payloadNotOfKind(tag.rawValue) }
        return constant
    }

    fileprivate func name() throws(TreeDecodingError) -> Name {
        guard case .name(let name) = payload else { throw .payloadNotOfKind(tag.rawValue) }
        return name
    }
}
