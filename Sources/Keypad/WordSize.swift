/// How many times as large as at the usual text size the functions' names on keys
/// are, so that they read evenly: one size for each that has room at it, which is
/// the largest at which every short name has, and one for the longer ones. A short
/// name has up to three letters, or is at most a tenth wider than the widest that
/// has, as erfi is. None is larger than the reader's text is, nor smaller than at the
/// usual size.
struct WordSize: Hashable {
    let short: Double
    let long: Double

    init(short: Double, long: Double) { (self.short, self.long) = (short, long) }

    /// The sizes on keys whose labels have `room` points across, for `names`, each
    /// as wide as `width` says at the usual text size, where the reader's text is
    /// `growth` times as large as that. A name with no room at the usual size does
    /// not make the others smaller.
    init(names: [String], room: Double, growth: Double, width: (String) -> Double) {
        func largest(_ widths: [Double]) -> Double {
            max(1, min(growth, room / max(1, widths.max() ?? room)))
        }
        let widths = names.map(width).filter { $0 <= room }
        let threeLetters = names.filter { $0.count <= 3 }.map(width).filter { $0 <= room }.max() ?? 0
        short = largest(widths.filter { $0 <= 1.1 * threeLetters })
        long = min(short, largest(widths.filter { $0 > 1.1 * threeLetters }))
    }

    /// The size of a name `width` points across at the usual size, on a key whose
    /// label has `room`.
    func size(ofWidth width: Double, in room: Double) -> Double { width * short <= room ? short : long }
}
