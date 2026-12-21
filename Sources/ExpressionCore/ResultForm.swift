/// One of the forms an exact answer is shown in. A tap on an answer turns
/// it through its forms in the order `Fraction.forms` gives them.
public enum ResultForm: Hashable, Sendable {
    /// The number itself, a whole number or a fraction in lowest terms.
    case exact(Fraction)
    /// The number in decimal, marked approximate unless it is the whole of
    /// it (`DecimalForm`).
    case decimal(DecimalForm)
    /// A fraction above 1 or below −1 as a whole number and a fraction
    /// between 0 and 1, the sign on the whole number: −7/2 is −3 and 1/2.
    case mixed(whole: WholeNumber, fraction: Fraction)

    /// The form as text: `-7/2`, `≈ 0.3333333333`, `-3 1/2`.
    public var text: String {
        switch self {
        case .exact(let number): Self.text(of: number)
        case .decimal(let form): form.text
        case .mixed(let whole, let fraction): whole.text + " " + Self.text(of: fraction)
        }
    }

    private static func text(of number: Fraction) -> String {
        number.isWhole ? number.numerator.text : number.numerator.text + "/" + number.denominator.text
    }
}

extension Fraction {
    /// The forms the number is shown in, in order: exact, then decimal, then
    /// a mixed number where there is one. The decimal form is left out when
    /// it is written as the exact form is, as for a whole number of at most
    /// `DecimalForm.significantDigits` digits.
    public var forms: [ResultForm] {
        let exact = ResultForm.exact(self)
        let decimal = ResultForm.decimal(DecimalForm(self))
        var forms = decimal.text == exact.text ? [exact] : [exact, decimal]
        if !isWhole, top > bottom {
            let (whole, rest) = top.quotientAndRemainder(dividingBy: bottom)
            forms.append(
                .mixed(
                    whole: WholeNumber(digits: whole.digits, isNegative: isNegative)!,
                    fraction: Fraction(isNegative: false, top: rest, bottom: bottom)))
        }
        return forms
    }
}
