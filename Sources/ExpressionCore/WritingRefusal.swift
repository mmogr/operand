/// Why a structure was not written as a tree. Writing never cuts a
/// structure short or changes it: what it cannot write it refuses.
public enum WritingRefusal: Error, Hashable, Sendable {
    /// An absolute value of a matrix: bars straight around a matrix read as
    /// a determinant, and reading refuses them (`barsAroundAMatrix`).
    case barsAroundAMatrix
    /// A list: in a row, items split by commas in brackets read as a tuple.
    case listNotHeld
    /// An equation, an inequality or a definition anywhere but the whole of the
    /// line, a row of a system or, for an equation, an item of a tuple; and an
    /// inequality with another as a side that makes no chain with it.
    case relationInsideASlot
    /// A system anywhere but the whole of the line.
    case systemNotWhole
    /// A row of a system that is no equation, inequality or chain.
    case rowWithoutARelation
    /// What stands in an answer or a request alone, as a number left free
    /// (`Head.ofAnswers`), which no key types.
    case onlyInAnAnswer
    /// The variable of an integral, a sum, a product, a limit or a
    /// derivative is not a name.
    case variableNotAName
    /// A function named as a head of the encoded form, which would read as
    /// that head.
    case functionNameIsAHead
    /// An angle in degrees of anything but a number with no sign: reading
    /// takes a minus before `30°` as −1 times it, and refuses a degree mark
    /// on anything else (`degreeNotOnANumber`).
    case degreeNotOnANumber
    /// A factorial of an angle, which reading refuses (`factorialOfAnAngle`).
    case factorialOfAnAngle
    /// What a definition defines is not a name, or a function of names.
    case definitionLeftSide
    /// The tree would pass its bounds, a matrix is past
    /// `MatrixCells.maximumRows` or `maximumColumns`, a system is past
    /// `SystemRows.maximum`, or the structure is
    /// past its own bounds.
    case tooLarge
    /// The identity source has none left.
    case identitiesExhausted
    /// A structure built in code with the wrong number of children for its
    /// head, a decimal with a scale below zero, or a matrix with no rows or
    /// rows of different lengths, which the reader never gives.
    case malformed
}
