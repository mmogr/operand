import ExpressionCore

extension Structure {
    /// About the most digits a number the engine works out exactly within the
    /// structure may have, counted and not worked out. A power has as many as
    /// its base, times its exponent, and n! no more than n times the digits of
    /// n. The structure is one with no free name.
    var mostDigits: Double {
        switch self {
        case .whole(let number): Double(number.digits.count)
        case .decimal(let number, let scale): Double(max(number.digits.count, scale + 1))
        case .name, .constant: 1
        case .operation(.pow, let parts): parts[0].mostDigits * max(1, parts[1].size) + parts[1].mostDigits
        case .operation(.factorial, let parts): parts[0].factorialDigits
        case .function(let name, let parts) where name.text == "gamma" && parts.count == 1: parts[0].factorialDigits
        case .operation(_, let children), .function(_, let children): children.reduce(0) { $0 + $1.mostDigits }
        case .matrix: .infinity
        }
    }

    private var factorialDigits: Double { max(1, size) * mostDigits }

    /// How far from 0 the number is, and infinite for one of more digits than
    /// a fraction holds. It is 1 for one that takes the engine to work out:
    /// most are not rational, and the engine works out no exact power with
    /// those. One that is rational, as 10! or √9, is not counted.
    private var size: Double {
        guard mostDigits <= Double(Fraction.maximumDigits) else { return .infinity }
        let form: DecimalForm
        do {
            form = DecimalForm(try exactValue())
        } catch {
            return error == .tooLarge ? .infinity : 1
        }
        return Double("\(form.digits)e\(form.exponent - form.digits.count + 1)") ?? .infinity
    }
}
