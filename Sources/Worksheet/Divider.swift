/// A section divider put in before a line, as the divider key does: the
/// line and those after it in its section become a new untitled section
/// after it, which starts the names afresh (docs/spec.md, Worksheet). The
/// lines keep their identities and their order.
extension Worksheet {
    mutating func divide(before id: LineID) throws(ChangeRefusal) {
        guard let (section, index) = place(of: id) else { throw .noSuchLine(id) }
        guard sections.count < Self.maximumSections else { throw .tooManySections }
        let moved = Array(sections[section].lines[index...])
        let divided = Section(id: SectionID(try makeIdentity()), title: "", lines: moved)
        sections[section].lines.removeSubrange(index...)
        sections.insert(divided, at: section + 1)
    }
}
