import EngineInterface

/// How the saved form (`SavedForm`) writes what is said beside a result. From
/// version 7 it writes each kind by itself. Before it a set had one name, and
/// only the sets below had one, so a worksheet in which every answer's has is
/// still written with those, in the version it was, and an app that reads no
/// later one opens it.
extension EngineResult.Remark {
    /// The names, with the sets they are read as. It gains none: a set that is
    /// not here is written in version 7.
    private static let named: [(name: String, remark: Self)] = [
        ("real-solutions-only", [.realSolutionsOnly]),
        ("every-number-except", [.everyNumberExcept]),
        ("any-whole-number", [.anyWholeNumber]),
        ("any-whole-number-real-solutions-only", [.anyWholeNumber, .realSolutionsOnly]),
        ("any-whole-number-except-zero", [.anyWholeNumberButZero]),
        ("any-whole-number-except-zero-real-solutions-only", [.anyWholeNumberButZero, .realSolutionsOnly]),
        ("not-where-it-divides-by-zero", [.notWhereItDividesByZero]),
        ("not-where-a-root-is-negative", [.notWhereARootIsNegative]),
        (
            "not-where-it-divides-by-zero-or-a-root-is-negative",
            [.notWhereItDividesByZero, .notWhereARootIsNegative]
        ),
        ("others-are-not-listed", [.othersLeftOut]),
        ("others-are-not-listed-and-not-where-it-divides-by-zero", [.othersLeftOut, .notWhereItDividesByZero]),
    ]

    /// The set a version before 7 names so, or `nil` if none does.
    init?(savedName: String) {
        guard let found = Self.named.first(where: { $0.name == savedName }) else { return nil }
        self = found.remark
    }

    /// The name a version before 7 has for the set, or `nil` if it has none.
    var savedName: String? { Self.named.first { $0.remark == self }?.name }

    /// Whether no version before 7 has a way to write it.
    var needsItsKindsWritten: Bool { !isEmpty && savedName == nil }
}
