import ExpressionCore

/// One of what a form of an answer lists, as it is shown: what it gives, a part for each
/// unknown, and what the numbers in it are held to.
///
/// Its numbers are counted as the answer counts them, and have letters where it is shown
/// (`Structure.naming(free:whole:)`).
public struct Solution: Hashable, Sendable {
    /// `x = 1` and `y = 2` of a pair, `1 < x ≤ 3` of a stretch, or a value that is of no
    /// unknown, as an integral.
    public let parts: [Structure]
    /// What its free and whole numbers are held to, all of which is to be true.
    public let held: [EngineResult.Condition.Statement]

    init(_ structure: Structure) {
        let (alone, statements) = structure.solution
        parts = if case .operation(.system, let items) = alone { items } else { [alone] }
        held = statements.compactMap { EngineResult.Condition.Statement($0, ofNumbers: true) }
    }
}

extension EngineResult.Form {
    /// What the form lists, in the order it does: itself where it is no list.
    public var solutions: [Solution] { expression.solutions.map(Solution.init) }
}

extension EngineResult {
    /// How many free numbers and how many whole ones the solution with the most has.
    public var numbers: (free: Int, whole: Int) {
        let solutions = cases.flatMap { one -> [Structure] in
            guard case .forms(let forms, _, _) = one.content else { return [] }
            return forms.flatMap(\.expression.solutions)
        }
        return (solutions.map { $0.count(of: .free) }.max() ?? 0, solutions.map { $0.count(of: .anyWhole) }.max() ?? 0)
    }
}

extension Structure {
    /// The structure with the letters in place of an answer's numbers, the first letter for
    /// the first number: how one that holds any is shown. What is saved keeps the numbers.
    public func naming(free: [Name], whole: [Name]) -> Structure {
        switch self {
        case .whole, .decimal, .name, .constant: return self
        case .operation(.free, let index), .operation(.anyWhole, let index):
            let names = if case .operation(.free, _) = self { free } else { whole }
            return index[0].count(to: names.count).map { .name(names[$0 - 1]) } ?? self
        case .operation(let head, let parts):
            return .operation(head, parts.map { $0.naming(free: free, whole: whole) })
        case .function(let name, let given): return .function(name, given.map { $0.naming(free: free, whole: whole) })
        case .matrix(let rows): return .matrix(rows.map { $0.map { $0.naming(free: free, whole: whole) } })
        }
    }

    /// How many numbers of a kind it has.
    fileprivate func count(of head: Head) -> Int {
        Set(parts.filter { if case .operation(head, _) = $0 { true } else { false } }).count
    }
}
