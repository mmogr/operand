import EngineInterface

/// Every remark there can be beside a result: each set of kinds that do not
/// contradict one another, but the empty one.
public enum RemarkCases {
    public static let all: [EngineResult.Remark] = {
        var sets: [Set<EngineResult.Remark.Kind>] = [[]]
        for kind in EngineResult.Remark.Kind.allCases { sets += sets.map { $0.union([kind]) } }
        return sets.compactMap(EngineResult.Remark.init).filter { !$0.isEmpty }
    }()

    /// Those a case of a reply says: what is said of a family's whole number is in the
    /// form, and is a remark only where the answer is shown.
    public static let ofACase = all.filter {
        $0.kinds.isDisjoint(with: [.anyWholeNumber, .anyWholeNumberButZero])
    }

    /// Those of one kind, in the order of the kinds, then those of two. Which
    /// kinds contradict one another is said of two at a time, so these say it all.
    public static let ofOneAndTwo =
        ofACase.filter { $0.kinds.count == 1 } + ofACase.filter { $0.kinds.count == 2 }
}
