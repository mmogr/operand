/// What a condition on a result says holds between two things: an inequality's
/// relation, or that they are not equal. No key types the second and no structure
/// holds it, so it is no `Comparison`.
public enum Relation: Hashable, Sendable {
    case comparison(Comparison)
    case notEqual

    /// The sign it is drawn as.
    public var sign: String {
        switch self {
        case .comparison(let comparison): comparison.sign
        case .notEqual: "≠"
        }
    }

    /// The words it is read in between the two, as an inequality's sign is.
    public func spokenForm(in language: SpokenLanguage = .english) -> String {
        switch self {
        case .comparison(let comparison): language.text(comparison.phrase)
        case .notEqual: language.text(.notEqual)
        }
    }
}
