/// Why an encoded tree was refused. The reader takes nothing it does not
/// know and fills in nothing that is missing: a file from a later version,
/// or one written wrongly, is refused whole rather than read as something
/// close to it.
///
/// A key, a kind and a role are named as they are spelt in the encoded form.
public enum TreeDecodingError: Error, Hashable, Sendable {
    /// More bytes than any well-formed tree's encoded form takes.
    case tooManyBytes(Int)
    /// The tree was written in a version of the form this reader does not
    /// read.
    case unsupportedVersion(Int)
    /// A node's `kind` is not one this version has.
    case unknownKind(String)
    /// A key the version does not have in this place, or a slot the kind
    /// has no role for, given twice or at all. The place is a node's kind,
    /// or `tree` for the outside of the encoded form.
    case unexpectedKey(String, place: String)
    /// A slot the kind always has is missing.
    case missingSlot(String, kind: String)
    /// An integral has one limit; a definite one has two and an indefinite
    /// one none.
    case oneLimit
    /// A matrix has a cell past `MatrixCells.maximumRows` or
    /// `MatrixCells.maximumColumns`.
    case matrixTooLarge
    /// A system has a row past `SystemRows.maximum`.
    case tooManyRows
    case invalidDigit(Int)
    case invalidName(String)
    /// A constant this version does not have.
    case unknownConstant(String)
    /// What the node holds besides its slots is not what its kind holds.
    case payloadNotOfKind(String)
    /// The tree reads, but is not well formed.
    case malformed(Malformation)
    /// The bytes are not JSON, or a key the form needs is missing, or a
    /// value is of the wrong type.
    case unreadable
    /// The bytes read as a tree, but are not the one spelling of it that the
    /// writer gives.
    case notCanonical
}
