import ExpressionCore
import Operations

/// What the engine is asked for to show the height of a curve at one number:
/// `expression` with `number`, which is exact, in place of `variable`. Every
/// other name in it must have its value put in already.
///
/// The doubles a curve is drawn from cannot be shown, as nothing says how many
/// of their digits are right: at 3.127 that of sin(x⁵⁰) is 0.985, and its
/// value 0.674. So the digits are the engine's own approximation of the exact
/// expression, and the doubles only say whether the curve has a point there.
public struct TraceRequest: Hashable, Sendable {
    let expression: Structure
    let variable: Name
    let number: Structure
    /// The three places the curve is asked for a point at. A double at the
    /// number alone can miss one, as that of √(x − 0.1 − 0.2) at 0.3 does,
    /// where rounding makes a 0 a little less than 0. The places a hair either
    /// side find the curve that the number is at the end of.
    let places: [Double]

    /// `near` is the double nearest `number`, and `hair` a distance too small
    /// to be seen.
    public init(_ expression: Structure, of variable: Name, at number: Structure, near: Double, hair: Double) {
        self.expression = expression
        self.variable = variable
        self.number = number
        places = [near - hair, near, near + hair]
    }

    /// Whether the encoded form can hold what the engine is asked.
    var isWithinBounds: Bool { (try? heights.encoded()) != nil && digits?.isWithinBounds != false }

    var heights: HeightsRequest { HeightsRequest(expression, of: variable, at: places) }

    /// What asks for the digits, or `nil` where the engine might work out a
    /// number of more digits than a `Fraction` holds, as for 1.000001^10000000.
    /// It could not be read. One that is not counted (`mostDigits`), as
    /// 1.001^(10!), is asked for: the engine makes no number of that size,
    /// and works the power out in decimals alone.
    var digits: EngineRequest? {
        let exact = expression.putting(number, for: variable)
        guard exact.mostDigits <= Double(Fraction.maximumDigits) else { return nil }
        let count = WholeNumber(digits: String(DecimalForm.significantDigits)).map(Structure.whole)
        return EngineRequest(operation: .approximate, expression: exact, arguments: [count].compactMap(\.self))
    }
}

/// The height of a curve at one number, as it may be shown.
public enum TracedHeight: Hashable, Sendable {
    /// The number to the digits of a decimal form, and whether they are not
    /// the whole of it.
    case value(DecimalForm, isApproximate: Bool)
    /// The curve has no point there.
    case noValue
    /// The engine could not work it out, or not to the digits shown.
    case notKnown

    /// What the engine's approximation says of the height where the curve is
    /// drawn, or not. One that is not a number is a complex number. A height
    /// past the largest double is one no curve is drawn to, as e^x at 800, but
    /// is a value; any other where the curve has no point is one its
    /// expression has over the complex numbers alone, as (√x)² at −4.
    init(_ form: EngineResult.Form, isDrawn: Bool) {
        let number: Fraction
        do {
            number = try form.expression.exactValue()
        } catch .needsEngine where !isDrawn {
            self = .noValue
            return
        } catch {
            self = .notKnown
            return
        }
        let decimal = DecimalForm(number)
        if !isDrawn, decimal.exponent < 308 {
            self = .noValue
        } else if form.isApproximate, !Self.hasTheDigits(form.expression) {
            self = .notKnown
        } else {
            self = .value(decimal, isApproximate: form.isApproximate || decimal.isApproximate)
        }
    }

    /// Whether an approximation has as many digits as a decimal form shows.
    /// They are counted, and are as right as the engine's Approximate gives
    /// them: nothing here can tell one that is wrong. The engine gives fewer
    /// than it is asked for where no more are shown, and none of a number
    /// it cannot tell from 0, as cosh x − sinh x at 4005.
    private static func hasTheDigits(_ approximation: Structure) -> Bool {
        switch approximation {
        case .whole(let number), .decimal(let number, _): number.digits.count >= DecimalForm.significantDigits
        default: false
        }
    }
}

extension Engine {
    /// The height `request` asks for. It throws only when it is cancelled:
    /// what the engine cannot do is a height that is not known.
    func trace(_ request: TraceRequest) async throws(EngineError) -> TracedHeight {
        do throws(EngineError) {
            let isDrawn = try await heights(request.heights).contains { $0 != nil }
            guard let digits = request.digits else { return .notKnown }
            guard let form = try await calculate(digits).forms.first else { return .notKnown }
            return TracedHeight(form, isDrawn: isDrawn)
        } catch {
            switch error {
            case .failed(.notDefined), .failed(.notFinite): return .noValue
            case .failed: return .notKnown
            case .cancelled, .superseded: throw error
            }
        }
    }
}

extension Structure {
    /// The structure with `number` in place of the name. It is for the
    /// expression of a curve, which has no template that takes a name of its
    /// own: the engine samples none.
    fileprivate func putting(_ number: Structure, for name: Name) -> Structure {
        switch self {
        case .name(name): number
        case .whole, .decimal, .name, .constant: self
        case .operation(let head, let children): .operation(head, children.map { $0.putting(number, for: name) })
        case .function(let function, let arguments):
            .function(function, arguments.map { $0.putting(number, for: name) })
        case .matrix(let rows): .matrix(rows.map { $0.map { $0.putting(number, for: name) } })
        }
    }
}
