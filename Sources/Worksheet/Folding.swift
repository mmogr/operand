/// Which sections are folded away, so only their dividers are drawn, and
/// which sections have a divider at all. A tap on a divider folds its
/// section or unfolds it. It is how the worksheet is shown, not part of it:
/// it is not saved and makes no step to undo.
public struct Folding: Hashable, Sendable {
    private var folded: Set<SectionID> = []

    public init() {}

    public func isFolded(_ section: SectionID) -> Bool {
        folded.contains(section)
    }

    /// Folds the section, or unfolds it if it is folded.
    public mutating func toggle(_ section: SectionID) {
        if folded.remove(section) == nil { folded.insert(section) }
    }

    /// Unfolds the section that holds the line `id` in `worksheet`, so a
    /// line the keypad edits is never folded away.
    public mutating func reveal(_ id: LineID, in worksheet: Worksheet) {
        guard let (section, _) = worksheet.place(of: id) else { return }
        folded.remove(worksheet.sections[section].id)
    }
}

extension Worksheet {
    /// Whether the section `id` has a divider drawn before it: every
    /// section does but the first while it is the only one and untitled,
    /// which is a worksheet with no division yet.
    public func hasDivider(_ id: SectionID) -> Bool {
        guard let index = index(of: id) else { return false }
        return index > 0 || sections.count > 1 || !sections[0].title.isEmpty
    }
}
