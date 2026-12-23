/// Where the keypad view draws each key of `KeyTable`: the template row of
/// a page and the five rows of a layer of the grid, each six columns wide, the same at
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
    /// first, with the keys that turn the grid from `layer`.
    static func templateRow(page: Int, layer: GridLayer) -> [Cell] {
        let page = (page % KeyTable.pageCount + KeyTable.pageCount) % KeyTable.pageCount
        return row(KeyTable.keys.filter { [.templates(page: page), .besideTemplates(layer)].contains($0.place.part) })
    }

    /// The rows of `layer` of the grid, top to bottom.
    static func grid(_ layer: GridLayer) -> [[Cell]] {
        let keys = KeyTable.keys.filter { $0.place.part == .grid(layer) }
        return (0..<gridRows).map { index in row(keys.filter { $0.place.row == index }) }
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
