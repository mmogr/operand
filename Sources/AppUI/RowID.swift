import Worksheet

/// What a line's row is known by in the worksheet's list: the line and the
/// section it is in. A lazy stack keeps the row it has for an identity, and
/// a row kept while its line moves to another section, as when a divider is
/// put in above it, belongs to the section the line has left and is not
/// drawn again. With the section in the identity, the line has a new row
/// there.
struct RowID: Hashable {
    let section: SectionID
    let line: LineID

    init(section: SectionID, line: LineID) {
        self.section = section
        self.line = line
    }

    /// The row of the line `line` of `worksheet`, or `nil` if it has none.
    init?(of line: LineID, in worksheet: Worksheet) {
        guard let section = worksheet.sections.first(where: { $0.lines.contains { $0.id == line } }) else { return nil }
        self.init(section: section.id, line: line)
    }

    /// The rows of the lines the list has, in order: those of each section of
    /// `worksheet` that is not folded away.
    static func shown(of worksheet: Worksheet, _ folding: Folding) -> [RowID] {
        worksheet.sections.filter { !folding.isFolded($0.id) }.flatMap { section in
            section.lines.map { RowID(section: section.id, line: $0.id) }
        }
    }
}

extension Worksheet {
    /// The lines of `section` above `line`, or `nil` where the whole section is
    /// beneath it, with its divider.
    func linesAbove(_ line: LineID, in section: Section) -> Set<LineID>? {
        let own = sections.prefix { $0.id != section.id }
        if own.contains(where: { $0.lines.contains { $0.id == line } }) { return nil }
        return Set(section.lines.prefix { $0.id != line }.map(\.id))
    }
}
