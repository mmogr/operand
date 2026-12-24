/// The two arrangements of the one table of keys, by the width the keypad is
/// given and nothing else: six rows of six, with the keys that change with the
/// tab above those that do not, or, where there is room across, four rows of
/// nine, with them beside. A rule about the arrangement, kept apart from the
/// view that draws it.
public enum KeypadArrangement: Hashable, Sendable, CaseIterable {
    case tall
    case wide

    /// The arrangement of a keypad `width` points across: wide where a key is
    /// then as wide as one of the tall arrangement on a closed phone, 57 points.
    public init(width: Double) {
        self = width < 580 ? .tall : .wide
    }

    /// The height at which a key of the wide arrangement is as tall as one of
    /// the tall arrangement on a closed phone, 48 points, or `nil` for the tall
    /// one, which takes the share of the height it is given.
    public var height: Double? {
        self == .wide ? 48 * Double(rows + 1) + KeypadView.spacing * Double(rows + 2) : nil
    }

    /// The columns of every row, and the rows of keys.
    var columns: Int { self == .tall ? 6 : 9 }
    var rows: Int { self == .tall ? 6 : 4 }
    /// The first column after the gap between the keys that change with the tab
    /// and those beside them, if there is one.
    var columnAfterGap: Int? { self == .wide ? 3 : nil }
    /// How much wider the gap is than the space between two keys.
    static let gap = 8.0

    /// The width of one column of a keypad `width` points across.
    func columnWidth(in width: Double) -> Double {
        let between = KeypadView.spacing * Double(columns + 1) + (columnAfterGap == nil ? 0 : Self.gap)
        return max(0, (width - between) / Double(columns))
    }

    /// A cell of a row: the key drawn there, or nothing, and the columns it
    /// covers.
    struct Cell: Hashable {
        let key: Key?
        let columns: Range<Int>
    }

    /// The rows of `face`, top to bottom.
    func rows(_ face: KeypadFace) -> [[Cell]] {
        let keys = KeyTable.keys.filter { face.parts.contains($0.place.part) }
        return (0..<rows).map { index in row(keys.filter { $0.place.cell(in: self).row == index }) }
    }

    /// The row holding `keys`, from its first column to its last, with an
    /// empty cell for each column no key covers.
    private func row(_ keys: [Key]) -> [Cell] {
        var cells: [Cell] = []
        var column = 0
        while column < columns {
            if let key = keys.first(where: { $0.place.cell(in: self).column == column }) {
                cells.append(Cell(key: key, columns: key.place.columns(in: self)))
                column += key.place.width
            } else {
                cells.append(Cell(key: nil, columns: column..<column + 1))
                column += 1
            }
        }
        return cells
    }
}
