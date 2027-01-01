import EngineInterface
import ExpressionCore

/// One form a line's answer is shown in (docs/spec.md, Results): maths,
/// drawn from a tree, a list of maths, such as solve's roots, or a number
/// written as text, and whether it is approximate, which is shown with ≈
/// before it, or in each rounded solution of `solutions`.
public struct AnswerForm: Hashable, Sendable {
    public let content: Content
    /// Whether the form is not the whole of the value: a decimal cut short,
    /// or a form the engine gave as approximate.
    public let isApproximate: Bool

    /// Whether it has cases that are not shown at first (`CasesForm.others`).
    public var hasOthers: Bool { if case .cases(let cases) = content { !cases.others.isEmpty } else { false } }

    public enum Content: Hashable, Sendable {
        case maths(ExpressionTree)
        /// Two or more items, each drawn from its tree, with a comma
        /// between: `x = −2, x = 2`. A tree holds no list, as a list is
        /// never typed (`ReadingRule.tuple`), so each item is a tree of its
        /// own.
        case list([ExpressionTree])
        /// One or more solutions of which one at least is rounded, each
        /// marked for itself: `x = 2, x ≈ 1.414213562`.
        case solutions([Solution])
        /// A decimal, as `0.3333333333` or `9.332621544×10^157`, or a mixed
        /// number, as `3 1/2`, without the mark.
        case text(String)
        /// An answer of several cases, of several unknowns, or with numbers left free.
        case cases(CasesForm)
    }

    /// One of `solutions`.
    public enum Solution: Hashable, Sendable {
        /// As it is, `x = 2`.
        case exact(ExpressionTree)
        /// The name, and its value to the digits shown: `x ≈ 1.414213562`.
        case rounded(ExpressionTree, ExpressionTree)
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
    /// number, which it sends with more digits than a decimal form shows,
    /// is rounded to those that one shows, and is approximate whatever its
    /// digits; solutions, of which one holds a decimal, are marked each for
    /// itself; any other is written as a tree, with each decimal
    /// in one it marks approximate rounded so; one that cannot be written is
    /// left out.
    ///
    /// A form that holds the constant for any whole number, as a family of
    /// solutions does, is written with `wholeNumber` in its place
    /// (`Structure.naming(wholeNumber:)`), and with the constant itself when
    /// that is `nil`. An answer of cases is written with letters of its own for its
    /// numbers, none of them in `used` (`CasesForm`).
    public func forms(wholeNumber: Name?, avoiding used: Set<Name> = []) -> [AnswerForm] {
        switch self {
        case .answered(.number(let number), _): number.forms.compactMap(Self.form)
        case .answered(.result(let result), _): result.answerForms(wholeNumber: wholeNumber, avoiding: used)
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
        if form.isApproximate, let solutions = form.expression.solutions,
            solutions.contains(where: \.value.holdsDecimal)
        {
            return Self.solutions(solutions)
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

    /// Solutions the engine marks approximate, one or a list. A solution that
    /// holds a decimal is rounded, and its value has the digits that number
    /// alone would be shown with, drawn as maths; any other is exact, as the
    /// engine writes no exact solution with a decimal beside a rounded one. A
    /// worksheet saved when it did, as for the 1 of x⁵ + x = 2, shows that
    /// one as `x ≈ 1` until it is solved again: its digits do not say that it
    /// is exact. `nil` if one cannot be written.
    private static func solutions(_ solutions: [(name: Name, value: Structure)]) -> AnswerForm? {
        let shown = solutions.compactMap { name, value -> AnswerForm.Solution? in
            guard value.holdsDecimal else {
                return tree(.operation(.equation, [.name(name), value])).map(AnswerForm.Solution.exact)
            }
            guard let left = tree(.name(name)), let right = tree(value.roundingDecimals()) else { return nil }
            return .rounded(left, right)
        }
        return shown.count == solutions.count ? AnswerForm(content: .solutions(shown), isApproximate: true) : nil
    }

    /// The tree an answer, or a part of one, is shown as: a power of e as the eˣ key types
    /// it (`Structure.withPowersOfE`).
    static func tree(_ structure: Structure) -> ExpressionTree? {
        try? ExpressionTree(writing: structure.withPowersOfE, ids: IdentitySource())
    }
}

extension EngineResult {
    /// The forms the result is shown in, as those of a line's answer are
    /// (`LineState.forms(wholeNumber:)`).
    public func answerForms(wholeNumber: Name? = nil, avoiding used: Set<Name> = []) -> [AnswerForm] {
        if forms.isEmpty { return CasesForm.forms(of: self, avoiding: used) }
        return forms.compactMap { LineState.form($0, wholeNumber: wholeNumber) }
    }
}

extension Structure {
    /// The solutions this is, one `x = value` or a list of them; `nil` for
    /// any other structure.
    fileprivate var solutions: [(name: Name, value: Structure)]? {
        let items = if case .operation(.list, let items) = self { items } else { [self] }
        let found = items.compactMap { item -> (name: Name, value: Structure)? in
            guard case .operation(.equation, let sides) = item, case .name(let name) = sides[0] else { return nil }
            return (name, sides[1])
        }
        return found.count == items.count ? found : nil
    }

    var holdsDecimal: Bool {
        switch self {
        case .decimal: true
        case .whole, .name, .constant: false
        case .operation(_, let children), .function(_, let children): children.contains(where: \.holdsDecimal)
        case .matrix(let rows): rows.contains { $0.contains(where: \.holdsDecimal) }
        }
    }

    /// The structure with each decimal in it rounded to the digits a decimal
    /// form shows (`DecimalForm`), and written as it writes them (`typeset`).
    /// The power of ten of one in a product is a factor of the product.
    func roundingDecimals() -> Structure {
        switch self {
        case .whole, .name, .constant: self
        case .decimal:
            if let value = try? exactValue() { .typeset(value) } else { self }
        case .operation(.mul, let factors):
            .operation(
                .mul,
                factors.flatMap { factor in
                    let rounded = factor.roundingDecimals()
                    if case .decimal = factor, case .operation(.mul, let parts) = rounded { return parts }
                    return [rounded]
                })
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

    /// `value` to the digits a decimal form shows, written as it writes them:
    /// in place, or as `1.414213562 × 10⁴⁰`.
    fileprivate static func typeset(_ value: Fraction) -> Structure {
        let form = DecimalForm(value)
        guard !form.isInPlace else { return rounded(value) }
        let digits = WholeNumber(digits: form.digits, isNegative: form.isNegative)!
        let places = form.digits.count - 1
        let ten = Structure.whole(WholeNumber(digits: "10")!)
        let power = WholeNumber(digits: String(form.exponent.magnitude), isNegative: form.exponent < 0)!
        return .operation(
            .mul,
            [places > 0 ? .decimal(digits, scale: places) : .whole(digits), .operation(.pow, [ten, .whole(power)])])
    }
}
