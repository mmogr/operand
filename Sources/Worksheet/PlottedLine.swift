import EngineInterface
import ExpressionCore
import Operations

/// The curve of a line (docs/spec.md, Graph): what Plot draws of it, which
/// is worked out from what the worksheet reads the line as and is never
/// kept, so it follows the line and the values it uses.
public enum LineCurve: Hashable, Sendable {
    case height(CurveHeight)
    /// A value the curve needs is being worked out.
    case waiting
    /// The line has no curve, for this reason, or for the one its state
    /// gives when this is `nil`.
    case none(PlotRefusal?)
}

extension Line {
    /// What Plot draws of the line, plotted or not. A line typed has the
    /// curve of what it says, with its names given their values. One an
    /// operation made has the curve of its result, in the form the engine
    /// gave first, if that is an expression.
    public var curve: LineCurve {
        let drawn: Structure
        if origin == nil {
            guard let reading else {
                if case .waitingForInput = state { return .waiting }
                return .none(nil)
            }
            drawn = reading
        } else {
            switch state {
            case .answered(.result(let result), _): drawn = result.forms[0].expression
            case .waiting, .waitingForInput: return .waiting
            default: return .none(nil)
            }
        }
        do throws(PlotRefusal) {
            return .height(try Plot.height(of: drawn, mayBeAnEquation: origin == nil))
        } catch {
            return .none(error)
        }
    }

    /// Whether Plot is offered on the line: it has a curve and is not
    /// plotted.
    public var isOfferedPlot: Bool {
        if plot == nil, case .height = curve { true } else { false }
    }

    /// Why the line, which is plotted, has no curve, where its state does not
    /// say so already.
    public var plotSentence: String? {
        if plot != nil, case .none(let refusal) = curve { refusal?.sentence } else { nil }
    }
}

extension Worksheet {
    /// The lowest number no plotted line has.
    var freePlot: Int {
        let taken = Set(sections.flatMap(\.lines).compactMap(\.plot))
        return (0...taken.count).first { !taken.contains($0) } ?? taken.count
    }
}
