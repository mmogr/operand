/// How many times as large as at the usual text size the functions' names on keys
/// are, so that they read evenly: one size for each number of letters, up to three,
/// four, and more, which is the largest at which every such name has room, and none more
/// than a quarter larger than the next, as sin is beside asin. None is larger than the
/// reader's text is, nor smaller than at the usual size.
struct WordSize: Hashable {
    let short: Double
    let middle: Double
    let long: Double

    /// How many times as large as the names a letter longer a name can be.
    private static let step = 1.25

    init(short: Double, middle: Double, long: Double) { (self.short, self.middle, self.long) = (short, middle, long) }

    /// The sizes on keys whose labels have `room` points across, for `names`, each
    /// as wide as `width` says at the usual text size, where the reader's text is
    /// `growth` times as large as that. A name with no room at the usual size does
    /// not make the others smaller.
    init(names: [String], room: Double, growth: Double, width: (String) -> Double) {
        func largest(_ letters: ClosedRange<Int>) -> Double {
            let widths = names.filter { letters.contains($0.count) }.map(width).filter { $0 <= room }
            return max(1, min(growth, room / max(1, widths.max() ?? room)))
        }
        long = largest(5...Int.max)
        middle = min(largest(4...4), long * Self.step)
        short = min(largest(0...3), middle * Self.step)
    }

    /// The size of `name`, `width` points across at the usual size, on a key whose
    /// label has `room`: by its letters, but as the short names where it has the room
    /// for that on a key of two columns.
    func size(of name: String, width: Double, in room: Double, isOnTwoColumns: Bool = false) -> Double {
        if isOnTwoColumns, width * short <= room { return short }
        return name.count <= 3 ? short : name.count == 4 ? middle : long
    }
}
