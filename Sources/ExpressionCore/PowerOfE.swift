/// The one way a power of e is written in what the app gives: as the eˣ key types it,
/// `e²` for `["exp",2]`, which the engine writes as a function. The two are one value,
/// and what is asked of the engine or saved is as the engine gave it.
extension Structure {
    /// The structure with each `exp( )` in it as a power of the constant e. One that this
    /// would take past the bounds is as it was, as a power has a part more.
    ///
    /// The parts are worked in a loop, as `withSignsBeforeFractions` works them, so a
    /// structure at its depth bound is worked on a small stack.
    public var withPowersOfE: Structure {
        var parts: [Structure] = []
        var children: [[Int]] = []
        var pending = [(part: self, parent: -1, place: 0)]
        while let (given, parent, place) = pending.popLast() {
            if parent >= 0 { children[parent][place] = parts.count }
            let held = given.held
            pending += held.enumerated().map { ($0.element, parts.count, $0.offset) }
            parts.append(given)
            children.append(Array(repeating: 0, count: held.count))
        }
        for index in parts.indices.reversed() {
            let held = children[index].map { parts[$0] }
            if case .function(Self.exponential, _) = parts[index], held.count == 1 {
                parts[index] = .operation(.pow, [.constant(.euler), held[0]])
            } else {
                parts[index] = parts[index].holding(held)
            }
        }
        do {
            try parts[0].checkBounds()
            return parts[0]
        } catch {
            return self
        }
    }

    /// The name the engine gives it by.
    private static let exponential = Name("exp")!
}
