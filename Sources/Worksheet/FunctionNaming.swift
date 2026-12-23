import ExpressionCore

extension Worksheet {
    /// The name for a new function on the line `id`: the first of f, g and h
    /// that no other line of its section defines, above or below, or `nil`
    /// when all three are taken or there is no such line. A name defined
    /// twice in a section is refused on the lower line.
    public func functionToDefine(at id: LineID) -> Name? {
        guard let place = place(of: id) else { return nil }
        let taken = sections[place.section].lines.filter { $0.id != id && $0.origin == nil }
            .compactMap(\.expression.nameDefined)
        return ["f", "g", "h"].compactMap { Name($0) }.first { !taken.contains($0) }
    }
}
