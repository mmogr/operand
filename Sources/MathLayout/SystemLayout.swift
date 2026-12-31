import ExpressionCore

/// A system laid out as print sets one: its rows one below another, set as a
/// matrix's rows are (`RowStack`), each starting at the left, after one brace
/// grown to cover them all. The signs of the rows are not lined up, since a row
/// may hold one sign or two, and a line of signs would leave a gap in each row.
/// Nothing closes it, as nothing may stand beside it.
extension NodeLayout {
    /// The space between the brace and the rows, in ems.
    static let braceGap = 3.0 / 18

    func system(_ assembly: inout Assembly, _ system: SystemRows) {
        let rows = system.rows.indices.map { extent(.row($0)) }
        let stack = RowStack(
            rows.map { ($0.ascent, $0.descent) }, width: rows.map(\.width).max() ?? 0, size: assembly.size,
            axis: assembly.axis)
        let brace = assembly.delimiter(.openBrace, covering: stack.extent, at: 0)
        let left = brace + Self.braceGap * assembly.size
        for row in rows.indices { assembly.slot(.row(row), rows[row], at: left, rise: stack.rises[row]) }
        assembly.hold(stack.extent, at: left, rise: 0)
    }
}
