import ExpressionCore

/// What `EXE` does on the line the keypad edits. Every line is worked out
/// as it changes, so `EXE` moves on: to the line after it, through every
/// section, or, on the last line, to a new empty line after it. On a last
/// line that is empty it does nothing, so pressing it again makes no run of
/// empty lines.
public enum Execution: Hashable, Sendable {
    /// The keypad moves to the line.
    case edit(LineID)
    /// The change makes a new empty line, which the keypad moves to, at
    /// `index` in the section.
    case start(Change, section: SectionID, index: Int)
    /// Nothing changes.
    case stay
}

extension Worksheet {
    /// What `EXE` does on the line `id`; `stay` if there is no such line.
    public func execution(on id: LineID) -> Execution {
        guard let (section, index) = place(of: id) else { return .stay }
        let lines = sections.flatMap(\.lines)
        if let next = lines.firstIndex(where: { $0.id == id }).map({ $0 + 1 }), next < lines.count {
            return .edit(lines[next].id)
        }
        guard !sections[section].lines[index].expression.root.nodes.isEmpty else { return .stay }
        let held = sections[section].id
        return .start(
            .insertLine(.empty, origin: nil, section: held, index: index + 1), section: held, index: index + 1)
    }

    /// The line at `index` in the section `id`, or `nil` if there is none.
    public func line(in id: SectionID, at index: Int) -> Line? {
        guard let section = self.index(of: id), sections[section].lines.indices.contains(index) else { return nil }
        return sections[section].lines[index]
    }
}
