extension ExpressionTree {
    /// An empty line: its own slot holding nothing, which is well formed and
    /// within every bound, so it is made without a check that could fail.
    public static let empty = ExpressionTree(unchecked: Slot())
}
