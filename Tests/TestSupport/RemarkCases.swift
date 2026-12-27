import EngineInterface

/// Every remark there can be beside a result: each set of kinds that do not
/// contradict one another, but the empty one.
public enum RemarkCases {
    public static let all: [EngineResult.Remark] = {
        var sets: [Set<EngineResult.Remark.Kind>] = [[]]
        for kind in EngineResult.Remark.Kind.allCases { sets += sets.map { $0.union([kind]) } }
        return sets.compactMap(EngineResult.Remark.init).filter { !$0.isEmpty }
    }()

    /// Those of one kind, in the order of the kinds, then those of two. Which
    /// kinds contradict one another is said of two at a time, so these say it all.
    static let ofOneAndTwo = all.filter { $0.kinds.count == 1 } + all.filter { $0.kinds.count == 2 }
}
