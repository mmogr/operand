import ExpressionCore
import Operations

/// The encoded form of a request to the engine and of the engine's reply,
/// the one way a tree crosses to the engine and back. It is UTF-8 JSON in
/// one spelling: no white space, the keys in the order below, `true` and
/// `false` for a flag, and every structure written as `StructureCoding.swift`
/// writes the expression inside its version (`E` below).
///
///     {"version":1,"operation":"solve","expression":E,"arguments":[E,...]}
///     {"version":1,"forms":[{"expression":E,"approximate":false},...],"checked":true}
///     {"version":1,"failed":"no-solution"}
///
/// A request names its operation by `OperationID`'s raw value, and has one
/// argument for each of the operation's parameters in `OperationTable`, so
/// none, as `[]`, for most. A reply is a result, with one or more forms in
/// the order a tap turns through them, or a failure, which names a sentence
/// of the fixed table (`Sentence`) by its key and carries no text of its
/// own. A key the table does not have is read as `could-not-do-this`, never
/// as the key's text, and is so not written back as it came.
/// `fixtures/expressions.json` holds a case of every kind of structure,
/// every worked example of the operation table, and every key of the
/// table, in this form, for the Swift tests and the engine's own to read.
///
/// Versions follow the structure's policy (`StructureCoding.swift`): until
/// the app's first release, version 1 may gain an operation, a head or a
/// constant. After it, a change to this form, or to the structure's encoded
/// form inside it, which carries no version of its own here, is a new
/// version of this form. The reader refuses more than `maximumEncodedBytes`
/// before it reads, another version before it reads on, and anything not
/// written in this spelling.
public enum EngineCoding {
    public static let version = 1
    /// The most bytes a request or a reply may take: what one structure may.
    public static let maximumEncodedBytes = Structure.maximumEncodedBytes
}

/// What the engine replies to a request.
public enum EngineReply: Hashable, Sendable {
    case result(EngineResult)
    case failed(Sentence)
}

/// Why an encoded request or reply was refused, or could not be encoded.
public enum EngineCodingError: Error, Hashable, Sendable {
    case tooManyBytes(Int)
    case unsupportedVersion(Int)
    /// Not the JSON of this form, at this byte offset.
    case unreadable(Int)
    case unknownOperation(String)
    /// A request without one argument for each of its operation's
    /// parameters.
    case argumentsDoNotFit
    case structure(StructureCodingError)
}

extension EngineRequest {
    /// The request in its encoded form, or why it has none: arguments that
    /// do not fit its operation, a structure past its bounds, or more bytes
    /// than the form allows.
    public func encoded() throws(EngineCodingError) -> [UInt8] {
        guard fitsItsOperation else { throw .argumentsDoNotFit }
        var bytes = Array(
            #"{"version":\#(EngineCoding.version),"operation":"\#(operation.rawValue)","expression":"#.utf8)
        bytes += try Self.expression(expression)
        bytes += Array(#","arguments":["#.utf8)
        for (index, argument) in arguments.enumerated() {
            if index > 0 { bytes.append(UInt8(ascii: ",")) }
            bytes += try Self.expression(argument)
        }
        bytes += Array("]}".utf8)
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        return bytes
    }

    /// The request `bytes` encode, or why there is none.
    public init(encoded bytes: [UInt8]) throws(EngineCodingError) {
        var reader = try EnvelopeReader(bytes)
        try reader.version()
        try reader.expect(#","operation":"#)
        let name = try reader.string()
        guard let operation = OperationID(rawValue: name) else { throw .unknownOperation(name) }
        try reader.expect(#","expression":"#)
        let expression = try reader.structure()
        try reader.expect(#","arguments":"#)
        let arguments = try reader.list(allowsNone: true) { reader throws(EngineCodingError) in try reader.structure() }
        try reader.end()
        self.init(operation: operation, expression: expression, arguments: arguments)
        guard fitsItsOperation else { throw .argumentsDoNotFit }
    }

    static func expression(_ structure: Structure) throws(EngineCodingError) -> [UInt8] {
        do {
            return try structure.encodedExpression()
        } catch {
            throw .structure(error)
        }
    }
}

extension EngineReply {
    /// The reply in its encoded form, or why it has none.
    public func encoded() throws(EngineCodingError) -> [UInt8] {
        var bytes = Array(#"{"version":\#(EngineCoding.version),"#.utf8)
        switch self {
        case .result(let result):
            bytes += Array(#""forms":["#.utf8)
            for (index, form) in result.forms.enumerated() {
                if index > 0 { bytes.append(UInt8(ascii: ",")) }
                bytes += Array(#"{"expression":"#.utf8) + (try EngineRequest.expression(form.expression))
                bytes += Array(#","approximate":\#(form.isApproximate)}"#.utf8)
            }
            bytes += Array(#"],"checked":\#(result.checked)}"#.utf8)
        case .failed(let sentence):
            bytes += Array(#""failed":"\#(sentence.rawValue)"}"#.utf8)
        }
        guard bytes.count <= EngineCoding.maximumEncodedBytes else { throw .tooManyBytes(bytes.count) }
        return bytes
    }

    /// The reply `bytes` encode, or why there is none.
    public init(encoded bytes: [UInt8]) throws(EngineCodingError) {
        var reader = try EnvelopeReader(bytes)
        try reader.version()
        try reader.expect(",")
        if reader.take(#""failed":"#) {
            let key = try reader.string()
            try reader.end()
            self = .failed(Sentence(key: key))
            return
        }
        try reader.expect(#""forms":"#)
        let forms = try reader.list(allowsNone: false) { reader throws(EngineCodingError) in
            try reader.expect(#"{"expression":"#)
            let expression = try reader.structure()
            try reader.expect(#","approximate":"#)
            let approximate = try reader.bool()
            try reader.expect("}")
            return EngineResult.Form(expression, isApproximate: approximate)
        }
        try reader.expect(#","checked":"#)
        let checked = try reader.bool()
        try reader.end()
        self = .result(EngineResult(forms[0], otherForms: Array(forms.dropFirst()), checked: checked))
    }
}
