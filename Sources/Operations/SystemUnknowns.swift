import ExpressionCore

/// The letters of a system that Solve can find, and those it finds unless others are
/// chosen.
public struct SystemLetters: Hashable, Sendable {
    /// Every letter in the system that has no value above, at least one: x, y and z, then
    /// the others the rule picks, then the rest, each as it comes. An answer gives them in
    /// this order.
    public let all: [Name]
    /// What the system is solved for as it is typed.
    public let unknowns: [Name]

    /// `nil` for what is no system of equations alone, as one with an inequality in it, and
    /// for one with no letter to find. `known` are the names a line above gives a value.
    ///
    /// The unknowns are picked by one rule, from how a system is usually written. Each row
    /// is to have one of its own:
    ///
    /// 1. A letter alone on the left of a row, one for each row: `F = m·a` is for F.
    /// 2. Then x, y and z, while a row that holds one has none of its own:
    ///    `x + y = s, x − y = d` is for x and y.
    /// 3. Then other letters, until there are as many as rows: the first in each row with none
    ///    of its own yet, and then in the order they come.
    public init?(of system: Structure, besides known: Set<Name> = []) {
        guard let equations = system.equationsOfASystem else { return nil }
        let rows = equations.map { $0.freeNames.filter { !known.contains($0) } }
        var seen: Set<Name> = []
        let letters = rows.joined().filter { seen.insert($0).inserted }
        guard !letters.isEmpty else { return nil }

        var picked: [Name] = []
        var rowsWithNone = Array(rows.indices)
        /// Gives each row that has none of its own the letter `pick` finds, if it is no other's.
        func give(_ pick: (Int) -> Name?) {
            rowsWithNone.removeAll { row in
                guard let name = pick(row), !picked.contains(name) else { return false }
                picked.append(name)
                return true
            }
        }
        give { row in equations[row].letterAloneOnTheLeft.flatMap { known.contains($0) ? nil : $0 } }
        let usual = Self.usual.filter(letters.contains)
        if rowsWithNone.contains(where: { !Set(rows[$0]).isDisjoint(with: usual) }) {
            give { row in usual.first { rows[row].contains($0) && !picked.contains($0) } }
            picked += usual.filter { !picked.contains($0) }
        }
        give { row in picked.count < rows.count ? rows[row].first { !picked.contains($0) } : nil }
        picked += letters.filter { !picked.contains($0) }.prefix(max(0, rows.count - picked.count))

        let first = usual.filter(picked.contains)
        let others = picked.filter { !first.contains($0) }
        unknowns = first + others
        all = usual + others + letters.filter { !usual.contains($0) && !others.contains($0) }
    }

    private static let usual = ["x", "y", "z"].compactMap { Name($0) }
}

extension Structure {
    /// The rows of a system that are each an equation, or `nil` for anything else.
    public var equationsOfASystem: [Structure]? {
        guard case .operation(.system, let rows) = self,
            rows.allSatisfy({ if case .operation(.equation, _) = $0 { true } else { false } })
        else { return nil }
        return rows
    }

    /// The letter that is the whole of an equation's left side.
    fileprivate var letterAloneOnTheLeft: Name? {
        if case .operation(.equation, let sides) = self, case .name(let name) = sides[0] { name } else { nil }
    }
}
