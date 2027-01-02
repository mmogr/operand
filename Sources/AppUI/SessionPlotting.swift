import Editor
import ExpressionCore
import Graph
import Observation
import Operations
import Worksheet

/// Plotting on the session: which lines have a curve is the worksheet's, so
/// each curve drawn or taken away is a step to undo and is saved, and the
/// graph is given them after every change and every answer, so each follows
/// its line.
extension Session {
    /// Whether the bubble beside the line shows Plot: the whole of a line is
    /// selected, or the caret is in a system whose tools are shown, and it has a
    /// curve not drawn yet, or one that needs names given values
    /// (`Worksheet.isOfferedPlot(_:)`).
    public var offersPlot: Bool {
        let isAllOfIt = editor.selection.map { $0 == editor.path.last?.selection }
        guard !isAsking, isAllOfIt ?? (editor.showsMatrixEdits && system != nil) else { return false }
        return history.present.isOfferedPlot(editing)
    }

    /// A tap on Plot: the edited line's curve is drawn, and its selection
    /// ends, so that the next key adds to the line. The names it needs values
    /// for are given them in the same step. A caret in a system stays where it is,
    /// and the system's tools are put away.
    public func plot() {
        guard offersPlot else { return }
        step {
            apply(.plotLine(editing))
            if editor.selection == nil { editor.showsMatrixEdits = false } else { editor.endSelection() }
        }
    }

    /// The line `id` as a touch and hold lifts it, to be dropped on the graph:
    /// the edited one while Plot is offered on it, so only one wholly
    /// selected that has a curve.
    func lifted(_ id: LineID) -> LiftedLine? {
        id == editing && editor.selection != nil && offersPlot ? LiftedLine(id.value) : nil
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
    /// Of a system it says so of each row, by its number, and then why not every
    /// solution is marked.
    func plotSentence(of line: Worksheet::Line) -> String? {
        if line.plot != nil, case .rows(let rows) = line.curve {
            let said = rows.enumerated().compactMap { index, row -> String? in
                let refusal: PlotRefusal? = if case .none(let refusal) = row { refusal } else { nil }
                return (refusal?.sentenceOfARow ?? plotsSaid[line.id.curve(index)]).map { Said.ofARow(index + 1, $0) }
            }
            let all = said + [plotsSaid[line.id.system]].compactMap(\.self)
            return all.isEmpty ? nil : all.joined(separator: " ")
        }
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

    /// The mark of each curve of a plotted line, a system's rows from the top down, each
    /// with whether it is drawn, as far as is known.
    func marks(of line: Worksheet::Line) -> [CurveMark] {
        let drawn = line.curve
        return (history.present.plots[line.id] ?? []).enumerated().map { index, slot in
            let curve = drawn[index]
            let comparison = if case .plane(let plane) = curve { plane.comparison } else { nil as Comparison? }
            return CurveMark(
                CurveStyle(slot: slot), isDrawn: curve.isDrawn && !graph.isMissing(line.id.curve(index)),
                comparison: comparison)
        }
    }

    /// Gives the graph the curves of each plotted line, and the systems whose rows
    /// cross. A line, or a row, with none is left out, so the curve it had goes.
    func draw() {
        let slots = history.present.plots
        var (curves, systems) = ([PlottedCurve](), [PlottedSystem]())
        for line in lines where line.plot != nil {
            let drawn = line.curve
            let rows = zip(line.drawnApart, slots[line.id] ?? []).enumerated().compactMap { index, row in
                Self.curve(drawn[index], id: line.id.curve(index), slot: row.1, of: row.0, on: line)
            }
            curves += rows
            if let request = line.crossingsToAsk {
                systems.append(PlottedSystem(id: line.id.system, curves: rows.map(\.id), request: request))
            }
        }
        graph.show(curves, systems: systems)
    }

    private static func curve(
        _ curve: LineCurve, id: Int, slot: Int, of tree: ExpressionTree, on line: Worksheet::Line
    ) -> PlottedCurve? {
        guard curve.isDrawn else { return nil }
        var height: PlottedCurve.Height?
        var plane: PlottedCurve.Plane?
        switch curve {
        case .height(let drawn):
            height = .init(drawn.expression, over: drawn.variable, isApproximate: line.isCurveApproximate)
        case .plane(let drawn): plane = .init(drawn.expression, comparison: drawn.comparison)
        case .waiting, .rows, .none: break
        }
        return PlottedCurve(id: id, style: CurveStyle(slot: slot), line: tree, height: height, plane: plane)
    }
}

/// The numbers the graph has for what is drawn of a line (`PlottedCurve.id`): the line's
/// own, and for each row of a system after the first a number no line has.
extension LineID {
    private static let numbers = Worksheet.maximumIdentity + 1

    func curve(_ row: Int) -> Int { value + row * Self.numbers }

    /// The system itself, past any row (`PlottedSystem.id`).
    var system: Int { curve(SystemRows.maximum) }

    /// The line that `curve` is of.
    static func ofCurve(_ curve: Int) -> LineID { LineID(curve % numbers) }
}
