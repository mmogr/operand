import ExpressionCore

/// What the engine is asked for once a result is shown and tapped: the
/// other forms of the result's first form, which the engine gives at once
/// alone (docs/spec.md, Results). The engine works only on `expression`,
/// and never works out the request that gave it again. It replies with a
/// result whose first form is `expression`, exact, as the engine writes it
/// once it has read it, then each other form in
/// the order a tap turns through them: its decimal, where it is a number
/// that is not rational, then its factored form and its expanded form,
/// each where it differs from those before. The reply says it was not
/// checked: the forms are of a value already checked, or not.
///
/// The first form is nearly always `expression` itself, but reading it can
/// rewrite it, as it does the derivative of acos(x/2), −2/(2√(4 − x²)),
/// which comes back with the 2s cancelled. Such a reply is set aside
/// (`Worksheet.takingForms`): the answer stays as it was, with no other
/// form.
///
/// It is encoded as `{"version":3,"forms":E}`, in the one spelling
/// `EngineCoding` documents, and its reply as any result is.
public struct FormsRequest: Hashable, Sendable {
    public let expression: Structure

    public init(_ expression: Structure) {
        self.expression = expression
    }

    /// The request in its encoded form, or why it has none: a structure past
    /// its bounds, or more bytes than the form allows.
    public func encoded() throws(EngineCodingError) -> [UInt8] {
        let bytes =
            Array(#"{"version":\#(EngineCoding.version),"forms":"#.utf8) + (try EngineRequest.expression(expression))
            + Array("}".utf8)
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        return bytes
    }

    /// The request `bytes` encode, or why there is none.
    public init(encoded bytes: [UInt8]) throws(EngineCodingError) {
        var reader = try EnvelopeReader(bytes)
        try reader.version()
        try reader.expect(#","forms":"#)
        let expression = try reader.structure()
        try reader.end()
        self.init(expression)
    }

    /// Whether the request has an encoded form.
    var isWithinBounds: Bool {
        (try? encoded()) != nil
    }
}
