import EngineInterface
import ExpressionCore
import Operations

/// The curve of a line (docs/spec.md, Graph): what Plot draws of it, which
/// is worked out from what the worksheet reads the line as and is never
/// kept, so it follows the line and the values it uses.
public enum LineCurve: Hashable, Sendable {
    case height(CurveHeight)
    /// An equation or an inequality in x and y.
    case plane(CurvePlane)
    /// A value the curve needs, or the answer it is of, is being worked out.
    case waiting
    /// The line has no curve, for this reason, or for the one its state
    /// gives when this is `nil`.
    case none(PlotRefusal?)
}

extension Line {
    /// What Plot draws of the line, plotted or not. A line typed has the
    /// curve of what it says, with its names given their values: its height, or
    /// where an equation or an inequality in x and y holds. One that
    /// holds a derivative, an integral, a sum, a product or a limit, and one
    /// an operation made, has the curve of its answer, in the form the
    /// engine gave first, if that is an expression. An indefinite integral's
    /// is drawn only if the engine checked it.
    public var curve: LineCurve {
        guard let reading else {
            if case .waitingForInput = state { return .waiting }
            return .none(nil)
        }
        guard origin != nil || reading.holdsAWorkedTemplate else {
            return Self.curve(typed: reading)
        }
        switch state {
        case .answered(.result(let result), let request):
            if result.check == .unchecked, reading.holdsAnIndefiniteIntegral { return .none(.unchecked) }
            guard let form = result.forms.first else { return .none(nil) }
            let (names, differentiated) = (namesAsked(by: request), nameDifferentiatedBy(request))
            return Self.curve { () throws(PlotRefusal) in
                try Plot.height(ofAnswer: form.expression, toQuestionIn: names, by: differentiated)
            }
        case .waiting: return .waiting
        case .asTyped:
            return switch Self.curve(typed: reading) {
            case .height, .waiting: .none(.notWorkedOut)
            case .plane: .none(.holdsAPartNotWorkedOut)
            case .none(let refusal): .none(refusal)
            }
        default: return .none(nil)
        }
    }

    /// Whether `curve` is near what the line says and not the whole of it, as
    /// the answer it is of is approximate: nothing worked out from it is exact.
    /// No line uses an approximate value (`LineError.holdsRounded`).
    public var isCurveApproximate: Bool { state.isApproximate }

    /// The curve of what a line typed says.
    private static func curve(typed reading: Structure) -> LineCurve {
        do throws(PlotRefusal) {
            if let plane = try Plot.plane(of: reading) { return .plane(plane) }
        } catch {
            return .none(error)
        }
        return curve { () throws(PlotRefusal) in try Plot.height(of: reading) }
    }

    private static func curve(_ height: () throws(PlotRefusal) -> CurveHeight) -> LineCurve {
        do throws(PlotRefusal) {
            return .height(try height())
        } catch {
            return .none(error)
        }
    }

    /// The names the answer to `request` may be drawn over: those free in
    /// what it asks about, with those of what goes in place of a name for
    /// that name, where the operation that made the line puts something
    /// there.
    private func namesAsked(by request: EngineRequest) -> [Name] {
        let names = Measure(request.expression).free
        guard let index = origin?.replacementIndex, let replaced = origin?.variables.first else { return names }
        let given = Measure(request.arguments[index]).free
        return names.filter { $0 != replaced && !given.contains($0) } + given
    }

    /// The name `request` differentiates by, when that is the whole of what
    /// it asks.
    private func nameDifferentiatedBy(_ request: EngineRequest) -> Name? {
        if request.operation == .differentiate { return origin?.variables.first }
        guard request.operation == .simplify, case .operation(.derivative, let parts) = request.expression else {
            return nil
        }
        return Measure.variable(.derivative, parts)
    }
}

extension Worksheet {
    /// The lowest number no plotted line has.
    var freePlot: Int {
        let taken = Set(sections.flatMap(\.lines).compactMap(\.plot))
        return (0...taken.count).first { !taken.contains($0) } ?? taken.count
    }
}
