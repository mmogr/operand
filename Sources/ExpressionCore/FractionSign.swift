/// The one rule by which a structure is drawn as another of the same value:
/// a fraction whose top is a negative number, −1 times something or a product
/// that starts with a negative number is minus the fraction with that sign
/// taken off its top. So `["div",["mul",-2,"x"],3]` is drawn −(2x/3), with the
/// minus before the fraction, and reads back as
/// `["mul",-1,["div",["mul",2,"x"],3]]`, as that does when it is typed.
///
/// A fraction whose bottom is a negative number, or a product that starts
/// with one, is as it was: `["div",["mul",-1,"x"],-2]` is drawn −x/−2.
///
/// `ExpressionTree.init(writing:)` writes what the rule gives, so a structure
/// reads back as it was written after this rule and no other (ADR 0008).
extension Structure {
    /// The structure with the sign of each fraction's top before the
    /// fraction, where the fraction is a term of a sum, a side of an equation,
    /// an inequality or a definition, an item between commas, a matrix's cell,
    /// or alone in the line or in a slot. A fraction that is a factor, or that a
    /// factorial's or a degree mark is written after, keeps its sign on its
    /// top: a minus before it would need brackets. Applied again, it changes
    /// nothing.
    ///
    /// The parts are worked in a loop, from the whole in and then back out, so
    /// a structure at its depth bound is worked on a small stack. A fraction
    /// whose top is a fraction is followed down to the last top, so a chain of
    /// them is followed again from each of its levels. A structure the rule
    /// would take past the bounds is as it was.
    public var withSignsBeforeFractions: Structure {
        // The parts, the whole first, each after the part that holds it, and
        // the places in `parts` of each part's children.
        var parts: [Structure] = []
        var children: [[Int]] = []
        var pending = [(part: self, parent: -1, place: 0)]
        while let (given, parent, place) = pending.popLast() {
            let isFactor = parent >= 0 && parts[parent].holdsFactors
            let part = isFactor ? given : given.withSignBefore
            if parent >= 0 { children[parent][place] = parts.count }
            let held = part.held
            pending += held.enumerated().map { ($0.element, parts.count, $0.offset) }
            parts.append(part)
            children.append(Array(repeating: 0, count: held.count))
        }
        for index in parts.indices.reversed() {
            parts[index] = parts[index].holding(children[index].map { parts[$0] })
        }
        do {
            try parts[0].checkBounds()
            return parts[0]
        } catch {
            return self
        }
    }

    /// Whether what this holds is written as an operand, side by side with
    /// others or before a mark, and not as a term or in a slot.
    private var holdsFactors: Bool {
        switch self {
        case .operation(.mul, _), .operation(.factorial, _), .operation(.degrees, _): true
        default: false
        }
    }

    /// A fraction whose top has a sign, as −1 times the fraction without it;
    /// anything else as it is. A top that is itself such a fraction has the
    /// sign of its own top.
    private var withSignBefore: Structure {
        var top = self
        var bottoms: [Structure] = []
        while case .operation(.div, let held) = top, held.count == 2 {
            bottoms.append(held[1])
            top = held[0]
        }
        guard !bottoms.isEmpty, bottoms.allSatisfy({ $0.withoutLeadingSign == nil }),
            let unsigned = top.withoutLeadingSign
        else { return self }
        return .operation(.mul, [.minusOne, bottoms.reversed().reduce(unsigned) { .operation(.div, [$0, $1]) }])
    }

    /// A negative number, or a product that starts with one, with the sign
    /// taken off; `nil` for anything else. A −1 goes with its sign, unless a
    /// number follows it.
    private var withoutLeadingSign: Structure? {
        if let unsigned = TreeWriter.unsigned(self) { return unsigned }
        guard case .operation(.mul, let items) = self, items.count > 1 else { return nil }
        if items[0] == .minusOne, !items[1].isNumber {
            return items.count == 2 ? items[1] : .operation(.mul, Array(items.dropFirst()))
        }
        return TreeWriter.unsigned(items[0]).map { .operation(.mul, [$0] + items.dropFirst()) }
    }

    /// The parts this holds, in order.
    private var held: [Structure] {
        switch self {
        case .whole, .decimal, .name, .constant: []
        case .operation(_, let items), .function(_, let items): items
        case .matrix(let rows): rows.flatMap { $0 }
        }
    }

    /// This with `parts` in place of the parts it holds, as many as they are.
    private func holding(_ parts: [Structure]) -> Structure {
        switch self {
        case .whole, .decimal, .name, .constant: return self
        case .operation(let head, _): return .operation(head, parts)
        case .function(let name, _): return .function(name, parts)
        case .matrix(let rows):
            var rest = parts[...]
            return .matrix(
                rows.map { row in
                    defer { rest = rest.dropFirst(row.count) }
                    return Array(rest.prefix(row.count))
                })
        }
    }
}
