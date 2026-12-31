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

    /// The height at which a key is as tall as on a closed phone, 48 points.
    public var height: Double { 48 * Double(rows) + KeypadView.spacing * Double(rows + 1) }

    /// The height of the rows where they and one more as tall fill `share`, with
    /// a space around each.
    public func height(sharing share: Double) -> Double {
        (share - KeypadView.spacing) * Double(rows) / Double(rows + 1) + KeypadView.spacing
    }

    /// The columns of every row, and the rows of keys.
    var columns: Int { self == .tall ? 6 : 9 }
    var rows: Int { self == .tall ? 6 : 4 }
    /// The first column after the gap between the keys that change with the tab
    /// and those beside them, if there is one.
    var columnAfterGap: Int? { self == .wide ? 3 : nil }
    /// How much wider the gap is than the space between two keys.
    static let gap = 8.0

    /// How wide each column is, before the gap and after it, and the gap
    /// itself, past the space there is between any two keys.
    struct Columns: Hashable {
        let before: Double
        let after: Double
        let gap: Double
    }

    /// The columns of a keypad `width` points across. Where the `fold` of a
    /// phone crosses a wide one from top to bottom, the gap is on it, so no key
    /// is.
    func columns(in width: Double, fold: ClosedRange<Double>? = nil) -> Columns {
        let spacing = KeypadView.spacing
        /// The width of each of `count` columns with a space around each.
        func each(of count: Int, in width: Double) -> Double {
            max(0, (width - spacing * Double(count + 1)) / Double(count))
        }
        guard let first = columnAfterGap else {
            let width = each(of: columns, in: width)
            return Columns(before: width, after: width, gap: 0)
        }
        guard let fold else {
            let width = each(of: columns, in: width - Self.gap)
            return Columns(before: width, after: width, gap: Self.gap)
        }
        // The tab's keys fill the side they are on, from its edge.
        let before = each(of: first, in: fold.lowerBound)
        return Columns(
            before: before, after: each(of: columns - first, in: width - fold.upperBound),
            gap: fold.upperBound - (before + spacing) * Double(first))
    }

    /// A cell of a row: the key drawn there, or nothing, and the columns it
    /// covers.
    struct Cell: Hashable {
        let key: Key?
        let columns: Range<Int>
    }

    /// The rows of `face`, top to bottom, with those of `added` that it shows.
    func rows(_ face: KeypadFace, adding added: [Key] = []) -> [[Cell]] {
        let keys = (KeyTable.keys + added).filter { face.parts.contains($0.place.part) }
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
