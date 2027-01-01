import EngineInterface

extension EngineResult {
    /// The case an answer gives first, which is that of what was typed, as an answer of
    /// that case alone says it; and one of a single case as it is.
    var first: Self {
        guard cases.count > 1 else { return self }
        return Self(cases: [cases[0]], isWhole: false) ?? self
    }
}
