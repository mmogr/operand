import ExpressionCore

/// A node laid out from the fragments of its slots, by the rules OpenType
/// MATH gives for each construct, simplified: a delimiter or a radical sign
/// is grown to a height and keeps its glyph's width, and a big operator is
/// always its display form, with a sum's and a product's limits above and
/// below it and an integral's at its right.
struct NodeLayout {
    let kind: NodeKind
    let style: Style
    let font: FontMetrics
    /// The extent of each slot's fragment, in the order of `kind.slots`.
    let extents: [Extent]

    /// TeX's `\nulldelimiterspace`, 1.2 pt in a 10 pt font: the space each
    /// side of a fraction, in ems.
    static let fractionSideSpace = 0.12

    var fragment: Fragment {
        var assembly = Assembly(font: font, size: style.size(font.constants))
        if let (text, glyphStyle) = kind.atomText {
            assembly.text(text, glyphStyle, at: 0)
        } else {
            lay(&assembly)
        }
        return assembly.fragment(kind.slots.map(\.role))
    }

    /// The extent of the slot of `role`.
    func extent(_ role: SlotRole) -> Extent {
        let index = kind.slots.firstIndex { $0.role == role }
        return index.map { extents[$0] } ?? Extent(width: 0, ascent: 0, descent: 0)
    }

    /// Whether the slot of `role` is drawn in brackets.
    func isBracketed(_ role: SlotRole) -> Bool {
        kind.slots.first { $0.role == role }.map { kind.isBracketed(role, holding: $0.slot) } ?? false
    }

    /// The size of a slot in `style`, as a multiple of the node's size.
    func scale(_ style: Style) -> Double {
        style.size(font.constants) / self.style.size(font.constants)
    }

    /// One case per kind, with no `default`, so a kind added to the model
    /// does not compile here until it is laid out; the lint counts each case
    /// as a branch.
    private func lay(_ assembly: inout Assembly) {  // swiftlint:disable:this cyclomatic_complexity
        switch kind {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .comparison,
            .factorial,
            .degree, .comma:
            break
        case .fraction:
            let (numerator, denominator) = Self.fraction(&assembly, extent(.numerator), extent(.denominator))
            assembly.slot(.numerator, extent(.numerator), at: numerator.left, rise: numerator.rise)
            assembly.slot(.denominator, extent(.denominator), at: denominator.left, rise: denominator.rise)
        case .power: power(&assembly)
        case .root(let index, _): root(&assembly, indexed: index != nil)
        case .function(let name, _):
            let width = assembly.text(name.text, name.functionStyle, at: 0)
            _ = assembly.slot(.argument, extent(.argument), at: width, bracketed: true)
        case .absoluteValue: enclose(&assembly, .bar, .bar)
        case .brackets: enclose(&assembly, .open, .close)
        case .integral(let limits, _, _): integral(&assembly, limited: limits != nil)
        case .sum: bigOperator(&assembly, .sum)
        case .product: bigOperator(&assembly, .product)
        case .limit: limit(&assembly)
        case .derivative: derivative(&assembly)
        case .matrix(let cells): matrix(&assembly, cells.size)
        case .system(let rows): system(&assembly, rows)
        }
    }

    /// The exponent is raised by the least of OpenType MATH's three rules
    /// that holds them all, and space is kept after it.
    private func power(_ assembly: inout Assembly) {
        let constants = font.constants
        let size = assembly.size
        let exponent = extent(.exponent)
        let width = assembly.slot(.base, extent(.base), at: 0, bracketed: isBracketed(.base))
        let rise = max(
            constants.superscriptShiftUp * size, assembly.ascent - constants.superscriptBaselineDropMax * size,
            constants.superscriptBottomMin * size + exponent.descent)
        assembly.slot(.exponent, exponent, at: width, rise: rise)
        assembly.widen(to: width + exponent.width + constants.spaceAfterScript * size)
    }

    /// The sign grows down from the top of the rule, which is a gap above
    /// the radicand, to the radicand's foot; the index sits on the sign at
    /// a fraction of its height, kerned over it.
    private func root(_ assembly: inout Assembly, indexed: Bool) {
        let constants = font.constants
        let size = assembly.size
        let radicand = extent(.radicand)
        let sign = font.measure("√", .upright)
        let rule = constants.radicalRuleThickness * size
        let ruleTop = radicand.ascent + constants.radicalVerticalGap * size + rule
        let height = max(ruleTop + radicand.descent, (sign.ascent + sign.descent) * size)
        var pen = 0.0
        if indexed {
            let index = extent(.index)
            let before = constants.radicalKernBeforeDegree * size
            let bottom = ruleTop - height + constants.radicalDegreeBottomRaise * height
            assembly.slot(.index, index, at: before, rise: bottom + index.descent)
            pen = max(0, before + index.width + constants.radicalKernAfterDegree * size)
        }
        let signWidth = sign.advance * size
        assembly.draw(
            .radicalSign, Extent(width: signWidth, ascent: ruleTop, descent: height - ruleTop), at: pen, rise: 0)
        pen += signWidth
        assembly.slot(.radicand, radicand, at: pen)
        assembly.draw(.rule, Extent(width: radicand.width, ascent: rule, descent: 0), at: pen, rise: ruleTop - rule)
        assembly.hold(
            Extent(width: 0, ascent: constants.radicalExtraAscender * size, descent: 0), at: pen, rise: ruleTop)
    }

    private func enclose(_ assembly: inout Assembly, _ open: Delimiter, _ close: Delimiter) {
        let contents = extent(.contents)
        let left = assembly.delimiter(open, covering: contents, at: 0)
        assembly.slot(.contents, contents, at: left)
        assembly.delimiter(close, covering: contents, at: left + contents.width)
    }
}

extension NodeKind {
    /// The text a node with no slots is drawn as, and its style.
    var atomText: (String, GlyphStyle)? {
        switch self {
        case .digit(let digit): (String(digit.value), .upright)
        case .decimalPoint: (".", .upright)
        case .name(let name): (name.text, .italic)
        case .constant(let constant): (constant.glyph, .upright)
        case .plus: ("+", .upright)
        case .minus: ("\u{2212}", .upright)
        case .times: ("×", .upright)
        case .divide: ("÷", .upright)
        case .equals: ("=", .upright)
        case .defines: (":=", .upright)
        case .comparison(let comparison): (comparison.sign, .upright)
        case .factorial: ("!", .upright)
        case .degree: ("°", .upright)
        case .comma: (",", .upright)
        case .fraction, .power, .root, .function, .absoluteValue, .brackets, .integral, .sum, .product, .limit,
            .derivative, .matrix, .system:
            nil
        }
    }
}

extension Constant {
    /// Upright, so Euler's number and the imaginary unit are told from the
    /// names `e` and `i`, which are italic.
    var glyph: String {
        switch self {
        case .pi: "π"
        case .euler: "e"
        case .imaginaryUnit: "i"
        case .infinity: "∞"
        case .wholeNumber: "k"
        }
    }
}
