/// A worksheet: sections in order, each an ordered list of lines
/// (docs/spec.md, Worksheet). There is always at least one section.
///
/// It is a value, and every change is a function from one worksheet to the
/// next (`applying(_:)`), so two worksheets are compared with `==` and a
/// past one is kept whole by keeping the value. After every change each
/// line's state is worked out again (`LineState`), so no line shows a
/// result its expression no longer gives.
///
/// Lines and sections are given identities by counting from
/// `nextIdentity`, which the worksheet holds: the same changes give the
/// same identities, and no identity is given twice, whatever is removed.
public struct Worksheet: Hashable, Sendable {
    /// The most lines a worksheet holds, in all its sections.
    public static let maximumLines = 1_000
    /// The most sections a worksheet holds.
    public static let maximumSections = 100
    /// The highest identity of a line or a section: 2³¹ − 1, as for a node
    /// (`NodeID.maximum`), so any JSON reader holds every identity exactly.
    public static let maximumIdentity = 2_147_483_647

    /// The sections, in order, each with its lines.
    public internal(set) var sections: [Section]
    /// The identity the next line or section is given. It is above every
    /// identity in the worksheet.
    public internal(set) var nextIdentity: Int

    /// A worksheet of one untitled section with no lines.
    public init() {
        sections = [Section(id: SectionID(1), title: "", lines: [])]
        nextIdentity = 2
    }

    /// The line with identity `id`, or `nil` if the worksheet has none.
    public func line(_ id: LineID) -> Line? {
        guard let (section, index) = place(of: id) else { return nil }
        return sections[section].lines[index]
    }

    /// Where the line with identity `id` is: its section's index and its
    /// own index there.
    func place(of id: LineID) -> (section: Int, index: Int)? {
        for (section, held) in sections.enumerated() {
            if let index = held.lines.firstIndex(where: { $0.id == id }) { return (section, index) }
        }
        return nil
    }

    /// The index of the section with identity `id`.
    func index(of id: SectionID) -> Int? {
        sections.firstIndex { $0.id == id }
    }

    /// The count of lines in every section.
    public var lineCount: Int {
        sections.reduce(0) { $0 + $1.lines.count }
    }

    /// An identity not given before, which the worksheet then counts past.
    mutating func makeIdentity() throws(ChangeRefusal) -> Int {
        guard nextIdentity <= Self.maximumIdentity else { throw .identitiesExhausted }
        defer { nextIdentity += 1 }
        return nextIdentity
    }
}
