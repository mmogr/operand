/// Selecting by a drag across a line, and whether a place lies in a
/// selection.
///
/// A drag runs from one place to another. When both are in one row, the
/// run between them is selected. When they are in different rows, the run
/// is taken in the innermost row that holds both: a place inside a template
/// counts there as the whole template, so the run reaches round it, as
/// dragging from inside a fraction's numerator to after `+ 1` selects the
/// fraction and `+ 1`.
extension ExpressionTree {
    /// The run a drag from `start` to `end` selects, or `nil` when either
    /// is no place in the tree, or the run between them is empty.
    public func span(from start: Cursor, to end: Cursor) -> Selection? {
        let (first, last) = (ancestry(of: start), ancestry(of: end))
        guard !first.isEmpty, !last.isEmpty else { return nil }
        for here in first {
            guard let there = last.first(where: { $0.slot == here.slot }) else { continue }
            let range = min(here.run.lowerBound, there.run.lowerBound)..<max(here.run.upperBound, there.run.upperBound)
            return range.isEmpty ? nil : Selection(slot: here.slot, range: range)
        }
        return nil
    }

    /// Whether `place` lies in `selection`: in its row, from its start to
    /// its end, or anywhere inside a template it holds.
    public func holds(_ selection: Selection, _ place: Cursor) -> Bool {
        guard contains(selection), let here = ancestry(of: place).first(where: { $0.slot == selection.slot }) else {
            return false
        }
        return selection.range.lowerBound <= here.run.lowerBound && here.run.upperBound <= selection.range.upperBound
    }

    /// Where `place` is in each row around it, from its own out to the
    /// line's: in its own row an empty run at its offset, and in each row
    /// further out the run of one that is the template it is inside. Empty
    /// when the tree has no such place.
    private func ancestry(of place: Cursor) -> [(slot: SlotReference, run: Range<Int>)] {
        guard contains(place) else { return [] }
        var rows = [(slot: place.slot, run: place.offset..<place.offset)]
        var slot = place.slot
        while case .slot(_, let id) = slot, let location = location(of: id) {
            rows.append((location.slot, location.offset..<location.offset + 1))
            slot = location.slot
        }
        return rows
    }
}
