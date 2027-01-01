import ExpressionCore
import Operations

/// The encoded form of a request to the engine and of the engine's reply,
/// the one way a tree crosses to the engine and back. It is UTF-8 JSON in
/// one spelling: no white space, the keys in the order below, `true` and
/// `false` for a flag, and every structure written as `StructureCoding.swift`
/// writes the expression inside its version (`E` below).
///
///     {"version":6,"operation":"solve","expression":E,"arguments":[E,...]}
///     {"version":6,"forms":E}
///     {"version":6,"cases":[{"checked":"symbolically","forms":[{"expression":E,"approximate":false},...]}]}
///     {"version":6,"cases":[{"where":[["ne","k",2]],"failed":"no-solution"},...],"others":"not-given"}
///     {"version":6,"failed":"cannot-solve"}
///     {"version":6,"sample":E,"variable":"x","values":[["a",1.5],...],"points":[0.5,...]}
///     {"version":6,"sample":E,"variable":"x","values":[...],"points":[0.5,...],"upward":"y","rises":[1.5,...]}
///     {"version":6,"heights":[0.25,null,...]}
///     {"version":6,"points":E,"variable":"x","places":[[0.5,1.5],...]}
///     {"version":6,"points":E,"variable":"x","places":[[0.5,1.5],...],"solved":"roots"}
///     {"version":6,"points":E,"meets":E,"variable":"x","places":[[0.5,1.5],...]}
///     {"version":6,"looked":1,"points":[{"kinds":["root"],"across":C,"height":C},...]}
///     {"version":6,"looked":2,"same":[1],"points":[]}
///
/// A request names its operation by `OperationID`'s raw value, and has one
/// argument for each of the operation's parameters in `OperationTable`, so
/// none, as `[]`, for most, and for Solve what it is to find (`Unknowns`); or it
/// asks for the other forms of a result's first form (`FormsRequest`). A reply is a
/// result, which is one case or several (`EngineCases.swift`), each with one or more
/// forms in the order a tap turns through them; or a failure, which names a sentence
/// of the fixed table (`Sentence`) by its key and carries no text of its
/// own. A key the table does not have is read as `could-not-do-this`, never
/// as the key's text, and is so not written back as it came. That an equation has no
/// solution is no failure: a case says it, and a reply that fails with it is refused.
/// The three with heights ask for those of a curve, or for an expression's
/// value at places in the plane, and give them (`HeightsRequest`), and the last
/// five ask for the points marked on one, for the exact forms of those of a
/// kind, or for where it meets another, and give them (`PointsRequest`): `C` is a coordinate,
/// `{"forms":[...],"checked":"..."}`, a height may be `null`, and `same` names
/// places by number and is there when `meets` was. The points,
/// the values, the places and the heights alone are doubles, each written in
/// as many digits as read back to it, and no other request or reply holds one.
/// `fixtures/expressions.json` holds a case of every kind of structure,
/// every worked example of the operation table, every key of the
/// table, and answers written by hand of every kind there is, in this form, for the
/// Swift tests and the engine's own to read.
///
/// Versions follow the structure's policy (`StructureCoding.swift`): until
/// the app's first release, a version may gain an operation, a head, a
/// constant, a sentence or a remark. Version 2 says how a result was
/// checked, where version 1 said only whether it was. Version 3 gives a
/// result's first form alone, and its other forms on a request of their
/// own, where version 2 gave a number's decimal with it. Version 4 writes each
/// kind of what is said beside a result by itself, under `remarks`, where
/// version 3 had one name for each set of them it could say, under `remark`.
/// Version 5 says where a result holds, under `only-where`. Version 6 has cases,
/// where every version before it had one, and more than one unknown.
/// After that release, a change to this form, or to the structure's encoded form
/// inside it, which carries no version of its own here, is a new
/// version of this form. The reader refuses more than `maximumEncodedBytes`
/// before it reads, another version before it reads on, and anything not
/// written in this spelling. The engine refuses too, as `too-large`, a
/// request whose decimals have more than 99,999 places between them, the
/// most the reader takes of one.
public enum EngineCoding {
    public static let version = 6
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
    /// parameters, or to solve for what is no unknown.
    case argumentsDoNotFit
    /// A request for heights at more points than it may have, with a point or
    /// a value that is not finite, or without one rise for each point.
    case pointsDoNotFit
    /// A request for the points marked on a curve in more places than it may
    /// have, or in one that is empty, not finite, or before the end of the
    /// one ahead of it.
    case placesDoNotFit
    /// Where a result holds is no statement, or more of them than there may be, or
    /// one of them twice.
    case conditionDoesNotFit
    /// The cases of a result are not the one way to say it (`AnswerShape.swift`).
    case casesDoNotFit
    /// The reply is none to what was asked, as one that solves for another name.
    case doesNotAnswer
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
        case .result(let result): bytes += try result.encodedCases() + Array("}".utf8)
        case .failed(let sentence):
            guard !Self.saidByACase.contains(sentence) else { throw .casesDoNotFit }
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
            let sentence = Sentence(key: try reader.string())
            try reader.end()
            guard !Self.saidByACase.contains(sentence) else { throw .casesDoNotFit }
            self = .failed(sentence)
            return
        }
        let result = try reader.cases()
        try reader.end()
        self = .result(result)
    }

    /// The reply to `request` that `bytes` encode, or why there is none: one that does
    /// not answer it is no reply to it, though it may be one to something else.
    public init(encoded bytes: [UInt8], to request: EngineRequest) throws(EngineCodingError) {
        try self.init(encoded: bytes)
        switch self {
        case .result(let result): guard result.answers(request) else { throw .doesNotAnswer }
        // That an equation has no value anywhere is said by a case.
        case .failed(let sentence):
            guard request.unknowns == nil || sentence != .notDefined else { throw .doesNotAnswer }
        }
    }

    /// The same of a request for the other forms of a result.
    public init(encoded bytes: [UInt8], to _: FormsRequest) throws(EngineCodingError) {
        try self.init(encoded: bytes)
        if case .result(let result) = self, !result.isOtherForms { throw .doesNotAnswer }
    }

    /// How many solutions there are where none is listed, which is an answer.
    private static let saidByACase: Set<Sentence> = [.noSolution, .noRealSolution, .everyNumber]
}
