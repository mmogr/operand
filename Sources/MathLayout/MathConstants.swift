/// The font's maths constants, in ems: each field is the OpenType MATH table
/// constant of the same name (the `MathConstants` subtable), and the TeX
/// parameter it stands for is named beside it (σ for a symbol font
/// parameter, ξ for an extension font parameter, The TeXbook, Appendix G).
/// A percentage in the table is a fraction here: 70% is 0.7.
///
/// A line is set in display style, so where the table gives a display-style
/// value and another, the field holds the display-style one, and layout uses
/// it at every size, scaled by the size.
public struct MathConstants: Hashable, Sendable {
    /// `AxisHeight`, σ22: the height of the maths axis, where a fraction's
    /// rule sits and on which brackets and big operators are centred.
    public var axisHeight: Double

    /// `FractionRuleThickness`, ξ8.
    public var fractionRuleThickness: Double
    /// `FractionNumeratorDisplayStyleShiftUp`, σ8: the least rise of a
    /// numerator's baseline.
    public var fractionNumeratorShiftUp: Double
    /// `FractionDenominatorDisplayStyleShiftDown`, σ11: the least drop of a
    /// denominator's baseline.
    public var fractionDenominatorShiftDown: Double
    /// `FractionNumDisplayStyleGapMin`, 3ξ8: the least gap between a
    /// numerator's ink and the rule.
    public var fractionNumeratorGapMin: Double
    /// `FractionDenomDisplayStyleGapMin`, 3ξ8.
    public var fractionDenominatorGapMin: Double

    /// `SuperscriptShiftUp`, σ13: the least rise of an exponent's baseline.
    public var superscriptShiftUp: Double
    /// `SuperscriptBaselineDropMax`, σ18: an exponent's baseline is at most
    /// this far below the top of its base.
    public var superscriptBaselineDropMax: Double
    /// `SuperscriptBottomMin`, a quarter of σ5: the least height of the
    /// bottom of an exponent's ink.
    public var superscriptBottomMin: Double
    /// `SubscriptShiftDown`, σ16: the least drop of a lower script.
    public var subscriptShiftDown: Double
    /// `SubscriptBaselineDropMin`, σ19: a lower script's baseline is at
    /// least this far below the bottom of what it is attached to.
    public var subscriptBaselineDropMin: Double
    /// `SubSuperscriptGapMin`, 4ξ8: the least gap between an upper and a
    /// lower script on one base.
    public var subSuperscriptGapMin: Double
    /// `SpaceAfterScript`, TeX's `\scriptspace`.
    public var spaceAfterScript: Double
    /// `ScriptPercentScaleDown`: the size of a script, as a fraction of the
    /// size it is attached at.
    public var scriptScale: Double
    /// `ScriptScriptPercentScaleDown`: the size of a script of a script, and
    /// the floor below which nothing is set.
    public var scriptScriptScale: Double

    /// `RadicalDisplayStyleVerticalGap`, ξ8 + σ5/4: the least gap between a
    /// radicand's ink and the radical's rule.
    public var radicalVerticalGap: Double
    /// `RadicalRuleThickness`, ξ8.
    public var radicalRuleThickness: Double
    /// `RadicalExtraAscender`, ξ8: the space kept above the rule.
    public var radicalExtraAscender: Double
    /// `RadicalKernBeforeDegree`, plain TeX's 5 mu before a root's index.
    public var radicalKernBeforeDegree: Double
    /// `RadicalKernAfterDegree`, plain TeX's -10 mu: negative, so the sign
    /// starts under the index.
    public var radicalKernAfterDegree: Double
    /// `RadicalDegreeBottomRaisePercent`, plain TeX's 60%: the height of the
    /// bottom of a root's index, as a fraction of the sign's height.
    public var radicalDegreeBottomRaise: Double

    /// `UpperLimitGapMin`, ξ9: the least gap between a big operator and its
    /// upper limit's ink.
    public var upperLimitGapMin: Double
    /// `UpperLimitBaselineRiseMin`, ξ11: the least rise of the upper limit's
    /// baseline above the operator.
    public var upperLimitBaselineRiseMin: Double
    /// `LowerLimitGapMin`, ξ10.
    public var lowerLimitGapMin: Double
    /// `LowerLimitBaselineDropMin`, ξ12: the least drop of the lower limit's
    /// baseline below the operator.
    public var lowerLimitBaselineDropMin: Double

    public init(
        axisHeight: Double, fractionRuleThickness: Double, fractionNumeratorShiftUp: Double,
        fractionDenominatorShiftDown: Double, fractionNumeratorGapMin: Double, fractionDenominatorGapMin: Double,
        superscriptShiftUp: Double, superscriptBaselineDropMax: Double, superscriptBottomMin: Double,
        subscriptShiftDown: Double, subscriptBaselineDropMin: Double, subSuperscriptGapMin: Double,
        spaceAfterScript: Double, scriptScale: Double, scriptScriptScale: Double, radicalVerticalGap: Double,
        radicalRuleThickness: Double, radicalExtraAscender: Double, radicalKernBeforeDegree: Double,
        radicalKernAfterDegree: Double, radicalDegreeBottomRaise: Double, upperLimitGapMin: Double,
        upperLimitBaselineRiseMin: Double, lowerLimitGapMin: Double, lowerLimitBaselineDropMin: Double
    ) {
        self.axisHeight = axisHeight
        self.fractionRuleThickness = fractionRuleThickness
        self.fractionNumeratorShiftUp = fractionNumeratorShiftUp
        self.fractionDenominatorShiftDown = fractionDenominatorShiftDown
        self.fractionNumeratorGapMin = fractionNumeratorGapMin
        self.fractionDenominatorGapMin = fractionDenominatorGapMin
        self.superscriptShiftUp = superscriptShiftUp
        self.superscriptBaselineDropMax = superscriptBaselineDropMax
        self.superscriptBottomMin = superscriptBottomMin
        self.subscriptShiftDown = subscriptShiftDown
        self.subscriptBaselineDropMin = subscriptBaselineDropMin
        self.subSuperscriptGapMin = subSuperscriptGapMin
        self.spaceAfterScript = spaceAfterScript
        self.scriptScale = scriptScale
        self.scriptScriptScale = scriptScriptScale
        self.radicalVerticalGap = radicalVerticalGap
        self.radicalRuleThickness = radicalRuleThickness
        self.radicalExtraAscender = radicalExtraAscender
        self.radicalKernBeforeDegree = radicalKernBeforeDegree
        self.radicalKernAfterDegree = radicalKernAfterDegree
        self.radicalDegreeBottomRaise = radicalDegreeBottomRaise
        self.upperLimitGapMin = upperLimitGapMin
        self.upperLimitBaselineRiseMin = upperLimitBaselineRiseMin
        self.lowerLimitGapMin = lowerLimitGapMin
        self.lowerLimitBaselineDropMin = lowerLimitBaselineDropMin
    }
}
