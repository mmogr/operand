import EngineInterface
import ExpressionCore
import Foundation

/// `fixtures/expressions.json`: the cases the Swift tests and the engine's
/// own tests both read, in the encoded form `EngineCoding` documents. It
/// is written from the Swift definitions, by `make fixtures`, and committed;
/// `scripts/check_fixtures_are_current.sh` fails when it is not what they
/// write.
///
/// It is one JSON object with one case a line: under `structures`, a case
/// of every kind of structure (`StructureCases`), each its name and its
/// expression; under `requests`, each worked example of the operation table
/// (`ExampleRequest`), each its name, its request and the reply to it; under
/// `forms`, each request for a result's other forms (`FormsExample`), each
/// its name, its request and the reply to it; under `remarks`, each kind of
/// remark, in their order, and then each two of them that one result may have
/// (`RemarkCases`), each named by its kinds, with a reply that says them; under
/// `conditions`, each shape of where a result holds, with a reply that says it,
/// and under `not-conditions`, a reply with each list that is none, which neither
/// side takes (`ConditionCases`); under `answers`, an answer of every kind there is,
/// written by hand, with what was asked, and under `not-answers`, a reply to one that
/// says it in another way, which neither side takes (`ReplyCases`); under
/// `failures`, each key of the table of sentences (`Sentence`), each named by
/// its key, with the reply that names it.
public enum EncodingFixture {
    /// The file's path from the root of the repository.
    public static let path = "fixtures/expressions.json"

    /// The bytes the definitions write.
    public static func bytes() throws -> [UInt8] {
        let structures = try StructureCases.all.map { name, structure in
            try line(name, "expression", try structure.encodedExpression())
        }
        let requests = try ExampleRequest.all.map { example in
            try line(example.name, "request", try example.request.encoded()) + Array(#","reply":"#.utf8)
                + (try EngineReply.result(example.result).encoded())
        }
        let forms = try FormsExample.all.map { example in
            try line(example.name, "request", try example.request.encoded()) + Array(#","reply":"#.utf8)
                + (try EngineReply.result(example.result).encoded())
        }
        let remarks = try RemarkCases.ofOneAndTwo.map { remark in
            let result = EngineResult(.init(try remarked()), check: .symbolic, remark: remark)
            let name = remark.inOrder.map(\.rawValue).joined(separator: " ")
            return try line(name, "said", try EngineReply.result(result).encoded())
        }
        let conditions = try ConditionCases.inACase.map { try line($0.name, "holds", ConditionCases.reply($0.encoded)) }
        let refused = try ConditionCases.refusedInACase.map {
            try line($0.name, "refused", ConditionCases.reply($0.encoded))
        }
        let answers = try ReplyCases.held.map { try line($0.name, "asked", $0.request, "answer", $0.reply) }
        let notAnswers = try ReplyCases.refused.map { try line($0.name, "asked", $0.request, "none", $0.reply) }
        // How many solutions there are is an answer, and every other sentence a failure.
        let failures = try Sentence.allCases.map { sentence in
            let reply =
                (try? EngineReply.failed(sentence).encoded()) == nil
                ? EngineReply.result(EngineResult(sentence)) : .failed(sentence)
            return try line(sentence.rawValue, "reply", try reply.encoded())
        }
        let head = Array(#"{"version":\#(EngineCoding.version),"structures":["#.utf8) + [10]
        return head + joined(structures) + Array(#"],"requests":["#.utf8) + [10] + joined(requests)
            + Array(#"],"forms":["#.utf8) + [10] + joined(forms)
            + Array(#"],"remarks":["#.utf8) + [10] + joined(remarks)
            + Array(#"],"conditions":["#.utf8) + [10] + joined(conditions)
            + Array(#"],"not-conditions":["#.utf8) + [10] + joined(refused)
            + Array(#"],"answers":["#.utf8) + [10] + joined(answers)
            + Array(#"],"not-answers":["#.utf8) + [10] + joined(notAnswers)
            + Array(#"],"failures":["#.utf8) + [10] + joined(failures) + Array("]}\n".utf8)
    }

    /// What the replies under `remarks` give as their one form: 1.
    public static func remarked() throws -> Structure {
        try Structure.decodeExpression(in: Array("1".utf8), at: 0).0
    }

    /// The committed file's bytes.
    public static func committed() throws -> [UInt8] {
        try CommittedFile.bytes(path)
    }

    /// The start of a case's line, its name then `key` and `value`; a case
    /// of the requests goes on with its reply, and each ends with `}`.
    private static func line(_ name: String, _ key: String, _ value: [UInt8]) throws -> [UInt8] {
        guard !name.contains("\"") && !name.contains("\\") else { throw EncodingFixtureError.nameNeedsAnEscape(name) }
        return Array(#"{"name":"\#(name)","\#(key)":"#.utf8) + value
    }

    /// A case's line with its question and the reply to it.
    private static func line(
        _ name: String, _ asked: String, _ question: [UInt8], _ key: String, _ reply: [UInt8]
    ) throws -> [UInt8] {
        try line(name, asked, question) + Array(#","\#(key)":"#.utf8) + reply
    }

    /// The cases, each closed and on its own line, with a comma between.
    private static func joined(_ lines: [[UInt8]]) -> [UInt8] {
        Array(lines.map { $0 + Array("}".utf8) }.joined(separator: Array(",\n".utf8))) + [10]
    }
}

/// Why the fixture could not be written.
public enum EncodingFixtureError: Error {
    /// A case's name holds a character JSON would escape.
    case nameNeedsAnEscape(String)
}
