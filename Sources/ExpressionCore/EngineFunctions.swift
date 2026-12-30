extension Name {
    /// The functions the engine has, which keep their own meaning: the names
    /// of `FUNCTIONS` in its bridge. No line defines one, so the sign
    /// after `sin(x)` is settled and drawn as after anything else that is no
    /// `f(x)` (`ExpressionTree.definableFunction`).
    public static let engineFunctions: Set<Name> = Set(
        [
            "sin", "cos", "tan", "cot", "sec", "csc", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh",
            "atanh", "exp", "ln", "log", "gamma", "erf", "erfi", "besselj",
        ].compactMap(Name.init))
}
