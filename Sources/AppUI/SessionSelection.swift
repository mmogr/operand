import ExpressionCore
import Worksheet

/// Selecting by touch on the session. Each gesture on a line other than the
/// one the keypad edits makes that line the one it edits first; then the
/// editor's `Line` selects (`LineSelection.swift`).
extension Session {
    /// A double tap, or a long press, on the line `id`, nearest `place`:
    /// the node there is selected.
    public func doubleTap(_ id: LineID, at place: Cursor) {
        guard open(id) else { return }
        editor.doubleTap(place)
    }

    /// A drag across the line `id`, from the place nearest where it began
    /// to the place nearest where it is: the run between them is selected.
    public func drag(_ id: LineID, from start: Cursor, to end: Cursor) {
        guard open(id) else { return }
        editor.drag(from: start, to: end)
    }

    /// The button at the end of what the keypad edits (`Line.openTools()`).
    public func openTools() {
        editor.openTools()
    }

    /// Selects the whole of what the keypad edits.
    public func selectLine() {
        editor.selectLine()
    }

    /// What the bubble beside the line says of the selected level when nothing,
    /// Plot among it, is offered on it for a reason worth saying
    /// (`Line.sentence(for:)`).
    public var noOffers: String? {
        guard !isAsking, !offersPlot, let selection = editor.selection, let line = history.present.line(editing)
        else { return nil }
        return editor.path.first { $0.selection == selection }.flatMap { line.sentence(for: $0) }
    }

    /// Makes the line `id` the one the keypad edits, if it is not; `false`
    /// when the worksheet has no such line.
    private func open(_ id: LineID) -> Bool {
        stopAsking()
        guard id != editing else { return true }
        guard let line = history.present.line(id) else { return false }
        editing = id
        editor = Line(editing: line.expression, face: editor.face, names: line.names)
        return true
    }
}
