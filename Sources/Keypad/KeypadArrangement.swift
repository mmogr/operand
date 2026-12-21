/// Where the keypad view draws each key of `KeyTable`: the template row of
/// a page and the five rows of the grid, each six columns wide, the same at
/// every size. A rule about the arrangement, kept apart from the view that
/// draws it.
enum KeypadArrangement {
    /// The columns of the template row and of the grid.
    static let columns = 6
    /// The rows of the grid.
    static let gridRows = 5

    /// A cell of a row: the key drawn there, or nothing, and the columns it
    /// covers.
    struct Cell: Hashable {
        let key: Key?
        let columns: Range<Int>
    }

    /// The template row on `page`, turned past the last page back to the
    /// first.
    static func templateRow(page: Int) -> [Cell] {
        let page = (page % KeyTable.pageCount + KeyTable.pageCount) % KeyTable.pageCount
        return row(KeyTable.keys.filter { $0.place.part == .templates(page: page) })
    }

    /// The grid's rows, top to bottom.
    static var grid: [[Cell]] {
        (0..<gridRows).map { index in row(KeyTable.keys.filter { $0.place.part == .grid && $0.place.row == index }) }
    }

    /// The row holding `keys`, from its first column to its last, with an
    /// empty cell for each column no key covers.
    private static func row(_ keys: [Key]) -> [Cell] {
        var cells: [Cell] = []
        var column = 0
        while column < columns {
            if let key = keys.first(where: { $0.place.column == column }) {
                cells.append(Cell(key: key, columns: key.place.columns))
                column = key.place.columns.upperBound
            } else {
                cells.append(Cell(key: nil, columns: column..<column + 1))
                column += 1
            }
        }
        return cells
    }
}
