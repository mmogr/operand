/// How many times as large as at the usual text size the functions' names on keys
/// are, so that they read evenly: one size for each that has room at it, which is
/// the largest at which every name of up to three letters has, and one for the
/// longer ones. None is larger than the reader's text is, nor smaller than at the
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
        func largest(_ names: [String]) -> Double {
            let widest = names.map(width).filter { $0 <= room }.max() ?? room
            return max(1, min(growth, room / max(1, widest)))
        }
        short = largest(names.filter { $0.count <= 3 })
        long = min(short, largest(names.filter { $0.count > 3 }))
    }

    /// The size of a name `width` points across at the usual size, on a key whose
    /// label has `room`.
    func size(ofWidth width: Double, in room: Double) -> Double { width * short <= room ? short : long }
}
