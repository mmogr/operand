/// An angle typed in degrees. Angles are radians, and there is no angle
/// mode: the degree key marks one number as degrees, as `sin(30°)`, and
/// the structure keeps the mark (`Head.degrees`), so the line is spoken and
/// written back as it was typed. `inRadians` is the form for the engine.
extension Structure {
    /// The structure in the form the engine is to be sent it, as nothing
    /// sends one yet: each angle in degrees written as its number times π/180, so `["degrees",30]` is
    /// `["mul",30,["div",["constant","pi"],180]]`. Everything else is as it
    /// was. A degree mark holds only a number, so this adds at most one
    /// level of nesting; a structure that then passes `maximumDepth` is
    /// refused when it is encoded. It calls itself once for each level, and
    /// a structure at the depth bound is rewritten on a small stack.
    public var inRadians: Structure {
        switch self {
        case .whole, .decimal, .name, .constant: self
        case .operation(.degrees, let held):
            .operation(.mul, held.map(\.inRadians) + [.operation(.div, [.constant(.pi), Self.halfTurn])])
        case .operation(let head, let held): .operation(head, held.map(\.inRadians))
        case .function(let name, let arguments): .function(name, arguments.map(\.inRadians))
        case .matrix(let rows): .matrix(rows.map { $0.map(\.inRadians) })
        }
    }

    /// 180, the degrees in π radians.
    private static let halfTurn = Structure.whole(WholeNumber(digits: "180")!)
}
