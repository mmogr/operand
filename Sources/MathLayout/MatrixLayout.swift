import ExpressionCore

/// A matrix laid out as a grid in square brackets, by TeX's rules for an
/// array, simplified: each column as wide as its widest cell, with its
/// cells centred in it; each row as tall as its tallest cell and never
/// shorter than a strut, its cells on one baseline; two rows pushed apart
/// where what they hold would come nearer than a gap; the grid centred on
/// the maths axis, between brackets grown to cover it. Square brackets, not
/// round ones, so a 1×1 matrix is not drawn as a pair of brackets, nor
/// after a name as a function applied.
extension NodeLayout {
    /// The space between two columns, in ems: TeX's `\arraycolsep` of 5 pt
    /// on each side, in a 10 pt font.
    static let columnGap = 1.0
    /// A row's least height above and below its baseline, in ems: TeX's
    /// strut of 0.7 and 0.3 of a 12 pt `\baselineskip`, in a 10 pt font.
    static let strut = (ascent: 0.84, descent: 0.36)
    /// The least space between what one row holds and what the next does, in
    /// ems, as TeX's `\lineskip` is, but wider, so each fraction in a column
    /// reads apart from the one below it. Rows of numbers are further apart
    /// than this by their struts alone.
    static let rowGap = 0.4

    func matrix(_ assembly: inout Assembly, _ size: MatrixSize) {
        let scale = assembly.size
        let rows = 0..<size.rows
        let columns = 0..<size.columns
        func cell(_ row: Int, _ column: Int) -> Extent { extent(.cell(row: row, column: column)) }
        let widths = columns.map { column in rows.map { cell($0, column).width }.max() ?? 0 }
        let held = rows.map { row in
            (
                ascent: columns.map { cell(row, $0).ascent }.max() ?? 0,
                descent: columns.map { cell(row, $0).descent }.max() ?? 0
            )
        }
        let ascents = held.map { max(Self.strut.ascent * scale, $0.ascent) }
        let descents = held.map { max(Self.strut.descent * scale, $0.descent) }
        // What is left of the gap between each row and the next once their
        // struts are counted.
        let gaps = zip(rows, rows.dropFirst()).map { above, below in
            let space = descents[above] - held[above].descent + ascents[below] - held[below].ascent
            return max(0, Self.rowGap * scale - space)
        }
        let height = zip(ascents, descents).map(+).reduce(0, +) + gaps.reduce(0, +)
        let gap = Self.columnGap * scale
        let grid = Extent(
            width: widths.reduce(0, +) + gap * Double(size.columns - 1), ascent: assembly.axis + height / 2,
            descent: height / 2 - assembly.axis)
        let left = assembly.delimiter(.openSquare, covering: grid, at: 0)
        var top = grid.ascent
        for row in rows {
            let rise = top - ascents[row]
            var across = left
            for column in columns {
                let extent = cell(row, column)
                assembly.slot(
                    .cell(row: row, column: column), extent, at: across + (widths[column] - extent.width) / 2,
                    rise: rise)
                across += widths[column] + gap
            }
            top = rise - descents[row] - (row < gaps.count ? gaps[row] : 0)
        }
        assembly.delimiter(.closeSquare, covering: grid, at: left + grid.width)
    }
}
