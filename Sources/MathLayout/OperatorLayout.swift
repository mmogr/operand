import ExpressionCore

/// Fractions and the templates that act on what follows them: an integral,
/// a sum, a product, a limit and a derivative.
extension NodeLayout {
    /// Where a part of a stacked template goes: the left end of its
    /// baseline, and the baseline's rise.
    struct Place {
        var left: Double
        var rise: Double
    }

    /// Draws a fraction's rule on the axis and gives where a numerator of
    /// extent `numerator` and a denominator of extent `denominator` go:
    /// each centred, and raised or dropped by the more of the shift and
    /// what keeps its gap from the rule.
    static func fraction(
        _ assembly: inout Assembly, _ numerator: Extent, _ denominator: Extent
    ) -> (numerator: Place, denominator: Place) {
        let constants = assembly.constants
        let size = assembly.size
        let side = fractionSideSpace * size
        let rule = constants.fractionRuleThickness * size
        let width = max(numerator.width, denominator.width)
        let rise = max(
            constants.fractionNumeratorShiftUp * size,
            assembly.axis + rule / 2 + constants.fractionNumeratorGapMin * size + numerator.descent)
        let drop = max(
            constants.fractionDenominatorShiftDown * size,
            denominator.ascent + constants.fractionDenominatorGapMin * size + rule / 2 - assembly.axis)
        assembly.draw(.rule, Extent(width: width, ascent: rule / 2, descent: rule / 2), at: side, rise: assembly.axis)
        assembly.widen(to: width + 2 * side)
        return (
            Place(left: side + (width - numerator.width) / 2, rise: rise),
            Place(left: side + (width - denominator.width) / 2, rise: -drop)
        )
    }

    /// The sign is centred on the axis, the limits are set as scripts at
    /// its right, kept apart by `subSuperscriptGapMin`, and the integrand
    /// and `d` and the variable follow, each after a thin space.
    func integral(_ assembly: inout Assembly, limited: Bool) {
        let constants = font.constants
        let size = assembly.size
        let sign = assembly.largeOperator(.integral, at: 0)
        var pen = sign.extent.width
        if limited {
            let upper = extent(.upperLimit)
            let lower = extent(.lowerLimit)
            let rise = max(
                constants.superscriptShiftUp * size,
                sign.rise + sign.extent.ascent - constants.superscriptBaselineDropMax * size,
                constants.superscriptBottomMin * size + upper.descent)
            var drop = max(
                constants.subscriptShiftDown * size,
                sign.extent.descent - sign.rise + constants.subscriptBaselineDropMin * size)
            drop += max(0, constants.subSuperscriptGapMin * size - (rise - upper.descent - lower.ascent + drop))
            assembly.slot(.upperLimit, upper, at: pen, rise: rise)
            assembly.slot(.lowerLimit, lower, at: pen, rise: -drop)
            pen += max(upper.width, lower.width) + constants.spaceAfterScript * size
        }
        pen += Row.thin * size
        assembly.slot(.integrand, extent(.integrand), at: pen)
        pen += extent(.integrand).width + Row.thin * size
        pen += assembly.text("d", .upright, at: pen)
        assembly.slot(.variable, extent(.variable), at: pen)
    }

    /// The sign is centred on the axis, with the upper limit above it and
    /// `variable = lower limit` below, all centred on one another, and the
    /// body after a thin space.
    func bigOperator(_ assembly: inout Assembly, _ operatorSign: LargeOperator) {
        let constants = font.constants
        let size = assembly.size
        let glyph = operatorSign.metrics(font)
        let upper = extent(.upperLimit)
        let lower = belowRow("=", .lowerLimit)
        let column = max(glyph.advance * size, upper.width, lower.width)
        let sign = assembly.largeOperator(operatorSign, at: (column - glyph.advance * size) / 2)
        let upperRise =
            sign.rise + sign.extent.ascent
            + max(constants.upperLimitBaselineRiseMin * size, constants.upperLimitGapMin * size + upper.descent)
        assembly.slot(.upperLimit, upper, at: (column - upper.width) / 2, rise: upperRise)
        let lowerRise =
            sign.rise - sign.extent.descent
            - max(constants.lowerLimitBaselineDropMin * size, constants.lowerLimitGapMin * size + lower.ascent)
        place(&assembly, "=", .lowerLimit, at: Place(left: (column - lower.width) / 2, rise: lowerRise))
        _ = assembly.slot(.body, extent(.body), at: column + Row.thin * size, bracketed: isBracketed(.body))
    }

    /// `lim` on the baseline, with `variable → target` below it as a lower
    /// limit, and the body after a thin space.
    func limit(_ assembly: inout Assembly) {
        let constants = font.constants
        let size = assembly.size
        let word = font.measure("lim", .upright).extent(size)
        let below = belowRow("→", .target)
        let column = max(word.width, below.width)
        assembly.text("lim", .upright, at: (column - word.width) / 2)
        let rise =
            -word.descent
            - max(constants.lowerLimitBaselineDropMin * size, constants.lowerLimitGapMin * size + below.ascent)
        place(&assembly, "→", .target, at: Place(left: (column - below.width) / 2, rise: rise))
        _ = assembly.slot(.body, extent(.body), at: column + Row.thin * size, bracketed: isBracketed(.body))
    }

    /// `d` over `d` and the variable, as a fraction, and the body after a
    /// thin space.
    func derivative(_ assembly: inout Assembly) {
        let partScale = scale(style.fractionPart)
        let letter = font.measure("d", .upright).extent(assembly.size * partScale)
        let variable = extent(.variable)
        let denominator = Extent(
            width: letter.width + variable.width, ascent: max(letter.ascent, variable.ascent),
            descent: max(letter.descent, variable.descent))
        let (top, bottom) = Self.fraction(&assembly, letter, denominator)
        assembly.text("d", .upright, at: top.left, rise: top.rise, scale: partScale)
        assembly.text("d", .upright, at: bottom.left, rise: bottom.rise, scale: partScale)
        assembly.slot(.variable, variable, at: bottom.left + letter.width, rise: bottom.rise)
        let left = assembly.width + Row.thin * assembly.size
        _ = assembly.slot(.body, extent(.body), at: left, bracketed: isBracketed(.body))
    }

    /// The extent of the row of the variable, `symbol` at a script's size,
    /// and the slot of `role`.
    private func belowRow(_ symbol: String, _ role: SlotRole) -> Extent {
        let glyph = font.measure(symbol, .upright).extent(style.superscript.size(font.constants))
        let left = extent(.variable)
        let right = extent(role)
        return Extent(
            width: left.width + glyph.width + right.width, ascent: max(left.ascent, glyph.ascent, right.ascent),
            descent: max(left.descent, glyph.descent, right.descent))
    }

    /// Places the variable, `symbol` at a script's size, and the slot of
    /// `role` as a row from `place`.
    private func place(_ assembly: inout Assembly, _ symbol: String, _ role: SlotRole, at place: Place) {
        let variable = extent(.variable)
        assembly.slot(.variable, variable, at: place.left, rise: place.rise)
        let width = assembly.text(
            symbol, .upright, at: place.left + variable.width, rise: place.rise, scale: scale(style.superscript))
        assembly.slot(role, extent(role), at: place.left + variable.width + width, rise: place.rise)
    }
}

extension Assembly {
    /// Draws `sign` from `left`, centred on the axis, and gives its extent
    /// and the rise of its baseline.
    mutating func largeOperator(_ sign: LargeOperator, at left: Double) -> (extent: Extent, rise: Double) {
        let extent = sign.metrics(font).extent(size)
        let rise = axis - (extent.ascent - extent.descent) / 2
        draw(.largeOperator(sign), extent, at: left, rise: rise)
        return (extent, rise)
    }
}
