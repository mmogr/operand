import ExpressionCore

/// Taking lines away: one, or every one. A worksheet that has lines is
/// never left with none, as the keypad always has one to edit: an empty line
/// takes the place of the last.
extension Worksheet {
    /// Whether `removeLine` of the line `id` would leave anything different:
    /// not of the one line of a worksheet when it is empty as it is.
    public func canRemove(_ id: LineID) -> Bool {
        guard let line = line(id) else { return false }
        return lineCount > 1 || !line.isNew
    }

    /// Whether `clear` would leave anything different.
    public var canClear: Bool {
        sections.count > 1 || !sections[0].title.isEmpty || lineCount != 1 || !sections[0].lines[0].isNew
    }

    /// The line the keypad goes to once the line `id` is removed: the one
    /// before it, through every section, and for the first the one after it.
    /// It is `nil` when `id` is the only one.
    public func neighbour(of id: LineID) -> (id: LineID, isBefore: Bool)? {
        let lines = sections.flatMap(\.lines).map(\.id)
        guard let index = lines.firstIndex(of: id), lines.count > 1 else { return nil }
        return index > 0 ? (lines[index - 1], true) : (lines[1], false)
    }

    mutating func applyRemoval(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .removeLine(let id):
            guard let (section, index) = place(of: id) else { throw .noSuchLine(id) }
            sections[section].lines.remove(at: index)
            // A divider with nothing under it could not be taken away.
            if sections[section].lines.isEmpty, sections.count > 1 { sections.remove(at: section) }
            if lineCount == 0 {
                sections[0].lines = [Line(id: LineID(try makeIdentity()), expression: .empty, origin: nil)]
            }
        case .clear:
            let line = Line(id: LineID(try makeIdentity()), expression: .empty, origin: nil)
            sections = [Section(id: SectionID(try makeIdentity()), title: "", lines: [line])]
        default: break
        }
    }
}

extension Line {
    /// Whether it is as a new line is: empty, and with nothing kept from
    /// what it held, as the mark of a curve is.
    fileprivate var isNew: Bool {
        expression.root.nodes.isEmpty && origin == nil && plot == nil && range == nil
    }
}
