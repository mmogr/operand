import EngineInterface
import ExpressionCore
import Plotting

/// What is said of a traced point, as it is drawn and as VoiceOver reads it.
/// The number along the axis is exact, and a height has ≈ before it when its
/// digits are not the whole of it, as an answer in the worksheet does.
struct TraceWords {
    private let name: String
    private let across: DecimalText
    private let height: TracedHeight?

    init(_ trace: Trace) {
        name = (trace.curve.height?.variable ?? GraphModel.usualName).text
        across = trace.across
        height = trace.height
    }

    /// "x = 1.5".
    var place: String { "\(name) = \(across.text)" }

    /// "y ≈ 2.236067977", or `nil` until the height comes.
    var value: String? {
        switch height {
        case nil: nil
        case .value(let height, let isApproximate): "y \(isApproximate ? "≈" : "=") \(DecimalText(height).text)"
        case .noValue: "No value here"
        case .notKnown: "Height not worked out"
        }
    }

    /// "x 1.5, y approximately 2.236067977".
    var spoken: String {
        let place = "\(name) \(across.spoken)"
        switch height {
        case nil: return place
        case .value(let height, let isApproximate):
            return "\(place), y \(isApproximate ? "approximately " : "")\(DecimalText(height).spoken)"
        case .noValue: return "\(place), no value here"
        case .notKnown: return "\(place), the height could not be worked out"
        }
    }
}
