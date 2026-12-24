/// Where the keypad view draws each key of `KeyTable`: the rows of a face, each
/// six columns wide, the same at every size. A rule about the arrangement, kept
/// apart from the view that draws it.
enum KeypadArrangement {
    /// The columns of every row.
    static let columns = 6
    /// The rows of keys.
    static let rows = 6

    /// A cell of a row: the key drawn there, or nothing, and the columns it
    /// covers.
    struct Cell: Hashable {
        let key: Key?
        let columns: Range<Int>
    }

    /// The rows of `face`, top to bottom.
    static func rows(_ face: KeypadFace) -> [[Cell]] {
        let keys = KeyTable.keys.filter { face.parts.contains($0.place.part) }
        return (0..<rows).map { index in row(keys.filter { $0.place.row == index }) }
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
