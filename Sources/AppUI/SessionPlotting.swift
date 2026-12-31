import Editor
import ExpressionCore
import Graph
import Observation
import Worksheet

/// Plotting on the session: which lines have a curve is the worksheet's, so
/// each curve drawn or taken away is a step to undo and is saved, and the
/// graph is given them after every change and every answer, so each follows
/// its line.
extension Session {
    /// Whether the bubble beside the line shows Plot: the whole of a line is
    /// selected, and it has a curve not drawn yet, or one that needs names
    /// given values (`Worksheet.isOfferedPlot(_:)`).
    public var offersPlot: Bool {
        guard replacing == nil, let selection = editor.selection, selection == editor.path.last?.selection else {
            return false
        }
        return history.present.isOfferedPlot(editing)
    }

    /// A tap on Plot: the edited line's curve is drawn, and its selection
    /// ends, so that the next key adds to the line. The names it needs values
    /// for are given them in the same step.
    public func plot() {
        guard offersPlot else { return }
        step {
            apply(.plotLine(editing))
            editor.endSelection()
        }
    }

    /// The line `id` as a touch and hold lifts it, to be dropped on the graph:
    /// the edited one while Plot is offered on it, so only one wholly
    /// selected that has a curve.
    func lifted(_ id: LineID) -> LiftedLine? {
        id == editing && offersPlot ? LiftedLine(id.value) : nil
    }

    /// A drop on the graph, or on its button: plots the line dropped, as a
    /// tap on Plot does. It gives whether it did, which is not so of one that
    /// is no longer lifted.
    func drop(_ dropped: [LiftedLine]) -> Bool {
        guard dropped.count == 1, dropped.first == lifted(editing) else { return false }
        plot()
        return true
    }

    /// A tap on the mark of the line `id`: its curve is taken away.
    public func unplot(_ id: LineID) {
        apply(.unplotLine(id))
    }

    /// Why the line, which is plotted, has no curve, as the worksheet or the
    /// engine says, or that its curve is the same as one drawn before it. It is
    /// `nil` when neither is so, when its state says why, and when the engine
    /// has not been asked, as before the graph is first shown. What the graph
    /// says is what was last taken in of it (`followPlots()`).
    func plotSentence(of line: Worksheet::Line) -> String? {
        let sentence = history.present.plotSentence(of: line.id) ?? (line.plot == nil ? nil : plotsSaid[line.id.value])
        guard let sentence, line.state.sentence?.hasPrefix(sentence) != true else { return nil }
        return sentence
    }

    /// Takes in what the graph says of its curves (`GraphModel.said`), and again
    /// each time it has said something else, for as long as the session is kept.
    /// It is taken in as an answer is (`takingIn`), as a sentence under a line
    /// makes its row another height. That is done once the change that had the
    /// graph say it is over, and not in the middle of it: the graph says that
    /// two curves are no longer the same as a slider gives a value, which SwiftUI
    /// does from inside its own pass, where the view cannot keep the lines in
    /// their places. So a line says what the graph said a moment before, until
    /// then.
    func followPlots() {
        let said = withObservationTracking {
            graph.said
        } onChange: { [weak self] in
            // The graph is the main actor's, so it changes there.
            MainActor.assumeIsolated { _ = self?.start { self?.followPlots() } }
        }
        if said != plotsSaid { takingIn { plotsSaid = said } }
    }

    /// The relation of a plotted line that shades a region, if it does.
    func comparison(of line: Worksheet::Line) -> Comparison? {
        if case .plane(let plane) = line.curve { plane.comparison } else { nil }
    }

    /// Whether the plotted line has a curve, as far as is known.
    func isDrawn(_ line: Worksheet::Line) -> Bool {
        if case .none = line.curve { return false }
        return !graph.isMissing(line.id.value)
    }

    /// Gives the graph the curve of each plotted line. A line with none is
    /// left out, so the curve it had goes.
    func draw() {
        graph.show(
            lines.compactMap { line in
                guard let plot = line.plot else { return nil }
                var height: PlottedCurve.Height?
                var plane: PlottedCurve.Plane?
                switch line.curve {
                case .height(let drawn):
                    height = .init(
                        drawn.expression, over: drawn.variable, isApproximate: line.isCurveApproximate)
                case .plane(let drawn): plane = .init(drawn.expression, comparison: drawn.comparison)
                case .waiting: break
                case .none: return nil
                }
                return PlottedCurve(
                    id: line.id.value, style: CurveStyle(slot: plot), line: line.expression, height: height,
                    plane: plane)
            })
    }
}
