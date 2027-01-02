import Graph
import Worksheet

/// A point of the graph taken to the worksheet: a line straight below its
/// curve's line that holds its coordinates, as one step to undo.
extension Session {
    /// Adds the line for `point`, as its label's button does, unfolds the
    /// section it is in, and gives it. It is `nil`, and nothing is added, when
    /// the height is not known or the curve's line is gone. A point where two
    /// curves meet goes below the line of the first. The edited line stays the
    /// one that is edited.
    func add(_ point: GraphPoint) -> LineID? {
        guard let curve = point.curves.first, let across = point.across.value.forms.first,
            let height = point.height?.value.forms.first
        else { return nil }
        let source = LineID.ofCurve(curve)
        let before = lines.count
        apply(.insertPoint(across: across, height: height, below: source))
        guard lines.count > before, let place = lines.firstIndex(where: { $0.id == source }) else { return nil }
        let added = lines[place + 1].id
        folding.reveal(added, in: history.present)
        return added
    }

    /// A drop on the lines: adds the point dropped, as it is now, if the graph
    /// still marks it.
    func drop(_ dropped: [LiftedPoint]) -> LineID? {
        guard dropped.count == 1, let point = graph.points.first(where: { LiftedPoint($0) == dropped[0] }) else {
            return nil
        }
        return add(point)
    }
}
