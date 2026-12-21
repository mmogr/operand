import ExpressionCore

/// A matrix laid out as a grid in square brackets, by TeX's rules for an
/// array, simplified: each column as wide as its widest cell, with its
/// cells centred in it; each row as tall as its tallest cell and never
/// shorter than a strut, its cells on one baseline; the grid centred on the
/// maths axis, between brackets grown to cover it. Square brackets, not
/// round ones, so a 1×1 matrix is not drawn as a pair of brackets, nor
/// after a name as a function applied.
extension NodeLayout {
    /// The space between two columns, in ems: TeX's `\arraycolsep` of 5 pt
    /// on each side, in a 10 pt font.
    static let columnGap = 1.0
    /// A row's least height above and below its baseline, in ems: TeX's
    /// strut of 0.7 and 0.3 of a 12 pt `\baselineskip`, in a 10 pt font.
    static let strut = (ascent: 0.84, descent: 0.36)

    func matrix(_ assembly: inout Assembly, _ size: MatrixSize) {
        let scale = assembly.size
        let rows = 0..<size.rows
        let columns = 0..<size.columns
        func cell(_ row: Int, _ column: Int) -> Extent { extent(.cell(row: row, column: column)) }
        let widths = columns.map { column in rows.map { cell($0, column).width }.max() ?? 0 }
        let ascents = rows.map { row in max(Self.strut.ascent * scale, columns.map { cell(row, $0).ascent }.max() ?? 0)
        }
        let descents = rows.map { row in
            max(Self.strut.descent * scale, columns.map { cell(row, $0).descent }.max() ?? 0)
        }
        let height = zip(ascents, descents).map(+).reduce(0, +)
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
            top = rise - descents[row]
        }
        assembly.delimiter(.closeSquare, covering: grid, at: left + grid.width)
    }
}
