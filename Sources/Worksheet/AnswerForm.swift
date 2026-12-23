import EngineInterface
import ExpressionCore

/// One form a line's answer is shown in (docs/spec.md, Results): maths,
/// drawn from a tree, a list of maths, such as solve's roots, or a number
/// written as text, and whether it is approximate, which is shown with ≈
/// before it.
public struct AnswerForm: Hashable, Sendable {
    public let content: Content
    /// Whether the form is not the whole of the value: a decimal cut short,
    /// or a form the engine gave as approximate.
    public let isApproximate: Bool

    public enum Content: Hashable, Sendable {
        case maths(ExpressionTree)
        /// Two or more items, each drawn from its tree, with a comma
        /// between: `x = −2, x = 2`. A tree holds no list, as a list is
        /// never typed (`ReadingRule.tuple`), so each item is a tree of its
        /// own.
        case list([ExpressionTree])
        /// A decimal, as `0.3333333333` or `9.332621544×10^157`, or a mixed
        /// number, as `3 1/2`, without the mark.
        case text(String)
    }
}

extension LineState {
    /// The forms the line's answer is shown in, in the order a tap turns
    /// through them; none when the line has no answer that is a value.
    ///
    /// A number the native arithmetic gave has its forms in the order
    /// `Fraction.forms` gives them: exact, as maths, then its decimal form,
    /// approximate when its digits are cut short (`DecimalForm`), then a
    /// mixed number where there is one; an exact form too long for a tree
    /// is left out. The engine's forms come in the order it gave them, a
    /// list as a list of its items. One it marks approximate that is a
    /// number, which it sends at 30 significant digits or more, is rounded
    /// to the digits a decimal form shows, and is approximate whatever its
    /// digits; any other is written as a tree, with each decimal in one it
    /// marks approximate rounded so, as `x ≈ 0.3472963553` for a root given
    /// as a decimal; one that cannot be written is left out.
    ///
    /// A form that holds the constant for any whole number, as a family of
    /// solutions does, is written with `wholeNumber` in its place
    /// (`Structure.naming(wholeNumber:)`), and with the constant itself when
    /// that is `nil`.
    public func forms(wholeNumber: Name?) -> [AnswerForm] {
        switch self {
        case .answered(.number(let number), _): number.forms.compactMap(Self.form)
        case .answered(.result(let result), _): result.answerForms(wholeNumber: wholeNumber)
        default: []
        }
    }

    /// The forms, with the constant for any whole number written as itself.
    public var forms: [AnswerForm] { forms(wholeNumber: nil) }

    private static func form(_ form: ResultForm) -> AnswerForm? {
        switch form {
        case .exact(let number): tree(number.structure).map { AnswerForm(content: .maths($0), isApproximate: false) }
        case .decimal(let decimal): AnswerForm(content: .text(decimal.number), isApproximate: decimal.isApproximate)
        case .mixed: AnswerForm(content: .text(form.text), isApproximate: false)
        }
    }

    static func form(_ form: EngineResult.Form, wholeNumber: Name? = nil) -> AnswerForm? {
        if form.isApproximate, let value = try? form.expression.exactValue() {
            return AnswerForm(content: .text(DecimalForm(value).number), isApproximate: true)
        }
        let rounded = form.isApproximate ? form.expression.roundingDecimals() : form.expression
        let expression = wholeNumber.map(rounded.naming(wholeNumber:)) ?? rounded
        if case .operation(.list, let items) = expression {
            let trees = items.compactMap(tree)
            guard trees.count == items.count else { return nil }
            return AnswerForm(content: .list(trees), isApproximate: form.isApproximate)
        }
        return tree(expression).map { AnswerForm(content: .maths($0), isApproximate: form.isApproximate) }
    }

    static func tree(_ structure: Structure) -> ExpressionTree? {
        try? ExpressionTree(writing: structure, ids: IdentitySource())
    }
}

extension EngineResult {
    /// The forms the result is shown in, as those of a line's answer are
    /// (`LineState.forms(wholeNumber:)`).
    public func answerForms(wholeNumber: Name? = nil) -> [AnswerForm] {
        forms.compactMap { LineState.form($0, wholeNumber: wholeNumber) }
    }
}

extension Structure {
    /// The structure with each decimal in it rounded to the digits a decimal
    /// form shows (`DecimalForm`).
    func roundingDecimals() -> Structure {
        switch self {
        case .whole, .name, .constant: self
        case .decimal:
            if let value = try? exactValue() { .rounded(value) } else { self }
        case .operation(let head, let children): .operation(head, children.map { $0.roundingDecimals() })
        case .function(let name, let arguments): .function(name, arguments.map { $0.roundingDecimals() })
        case .matrix(let rows): .matrix(rows.map { $0.map { $0.roundingDecimals() } })
        }
    }

    /// `value` to the digits a decimal form shows (`DecimalForm`): those
    /// digits after the point, times ten to the power of the first digit plus
    /// one, or a whole number when none is after the point.
    static func rounded(_ value: Fraction) -> Structure {
        let form = DecimalForm(value)
        let scale = form.digits.count - 1 - form.exponent
        let digits = form.digits + String(repeating: "0", count: max(0, -scale))
        let number = WholeNumber(digits: digits, isNegative: form.isNegative)!
        return scale > 0 ? .decimal(number, scale: scale) : .whole(number)
    }
}
