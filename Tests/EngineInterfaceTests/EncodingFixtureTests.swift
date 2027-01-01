import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// `fixtures/expressions.json`, which the engine's own tests read too: it is
/// what the Swift definitions write, and every case in it decodes and
/// encodes again unchanged.
struct EncodingFixtureTests {
    /// A case of the committed file: its name, and the bytes of each
    /// encoded value on its line, by key.
    private struct Case {
        let name: String
        let values: [(key: String, bytes: [UInt8])]
    }

    @Test func theFixtureIsWhatTheDefinitionsWrite() throws {
        #expect(try EncodingFixture.committed() == EncodingFixture.bytes())
    }

    @Test func everyStructureDecodesAndEncodesAgainUnchanged() throws {
        let cases = try Self.cases().filter { $0.values.first?.key == "expression" }
        #expect(cases.map(\.name) == StructureCases.all.map(\.name))
        for (found, (name, structure)) in zip(cases, StructureCases.all) {
            let bytes = try #require(found.values.first).bytes
            let (decoded, end) = try Structure.decodeExpression(in: bytes, at: 0)
            #expect(end == bytes.count && decoded == structure, "\(name)")
            #expect(try decoded.encodedExpression() == bytes, "\(name)")
        }
    }

    @Test func everyRequestAndReplyDecodesAndEncodesAgainUnchanged() throws {
        // The worked examples' requests come before the requests for forms.
        let cases = try Self.cases().filter { $0.values.first?.key == "request" }.prefix(ExampleRequest.all.count)
        #expect(cases.map(\.name) == ExampleRequest.all.map(\.name))
        for (found, example) in zip(cases, ExampleRequest.all) {
            let (name, request, result) = (example.name, example.request, example.result)
            #expect(found.values.map(\.key) == ["request", "reply"], "\(name)")
            let (requestBytes, replyBytes) = (found.values[0].bytes, found.values[1].bytes)
            #expect(try EngineRequest(encoded: requestBytes) == request, "\(name)")
            #expect(try EngineRequest(encoded: requestBytes).encoded() == requestBytes, "\(name)")
            #expect(try EngineReply(encoded: replyBytes) == .result(result), "\(name)")
            #expect(try EngineReply(encoded: replyBytes).encoded() == replyBytes, "\(name)")
        }
    }

    @Test func everyRequestForOtherFormsAndItsReplyDecodesAndEncodesAgainUnchanged() throws {
        let examples = try FormsExample.all
        let cases = try Self.cases().filter { $0.values.first?.key == "request" }.dropFirst(ExampleRequest.all.count)
        #expect(cases.map(\.name) == examples.map(\.name))
        for (found, example) in zip(cases, examples) {
            let (requestBytes, replyBytes) = (found.values[0].bytes, found.values[1].bytes)
            #expect(try FormsRequest(encoded: requestBytes) == example.request, "\(example.name)")
            #expect(try FormsRequest(encoded: requestBytes).encoded() == requestBytes, "\(example.name)")
            #expect(try EngineReply(encoded: replyBytes) == .result(example.result), "\(example.name)")
        }
    }

    /// The bridge's tests read these too, and hold its kinds to them.
    @Test func everyKindOfRemarkAndEachTwoThatGoTogetherDecodeAndEncodeAgainUnchanged() throws {
        let cases = try Self.cases().filter { $0.values.first?.key == "said" }
        #expect(cases.map(\.name) == RemarkCases.ofOneAndTwo.map { $0.inOrder.map(\.rawValue).joined(separator: " ") })
        for found in cases {
            let bytes = try #require(found.values.first).bytes
            let remark = try #require(EngineResult.Remark(rawValues: found.name.split(separator: " ").map(String.init)))
            let result = EngineResult(.init(try EncodingFixture.remarked()), check: .symbolic, remark: remark)
            #expect(try EngineReply(encoded: bytes) == .result(result), "\(found.name)")
            #expect(try EngineReply(encoded: bytes).encoded() == bytes, "\(found.name)")
        }
    }

    /// The bridge's tests write the first and refuse the others too.
    @Test func whereAResultHoldsDecodesAndEncodesAgainUnchangedAndWhatIsNoConditionIsRefused() throws {
        let cases = try Self.cases()
        let held = cases.filter { $0.values.first?.key == "holds" }
        #expect(held.map(\.name) == ConditionCases.inACase.map(\.name))
        for found in held {
            let bytes = try #require(found.values.first).bytes
            guard case .result(let result) = try EngineReply(encoded: bytes) else {
                Issue.record("\(found.name) is a failure")
                continue
            }
            #expect(result.onlyWhere != nil && result.remark.isEmpty, "\(found.name)")
            #expect(try EngineReply.result(result).encoded() == bytes, "\(found.name)")
        }
        let refused = cases.filter { $0.values.first?.key == "refused" }
        #expect(refused.map(\.name) == ConditionCases.refusedInACase.map(\.name))
        for found in refused {
            let bytes = try #require(found.values.first).bytes
            #expect(throws: EngineCodingError.self, "\(found.name)") { try EngineReply(encoded: bytes) }
        }
    }

    /// The bridge's tests read these too: what one side writes the other takes, and
    /// neither takes one of the others, or any part of it.
    @Test func everyAnswerWrittenByHandReadsAndIsWrittenAgainAndNoOtherIsTaken() throws {
        let cases = try Self.cases()
        let held = cases.filter { $0.values.last?.key == "answer" }
        #expect(held.map(\.name) == ReplyCases.held.map(\.name))
        for found in held {
            let (asked, answer) = (found.values[0].bytes, found.values[1].bytes)
            let request = try EngineRequest(encoded: asked)
            #expect(try request.encoded() == asked, "\(found.name)")
            #expect(try EngineReply(encoded: answer, to: request).encoded() == answer, "\(found.name)")
        }
        let refused = cases.filter { $0.values.last?.key == "none" }
        #expect(refused.map(\.name) == ReplyCases.refused.map(\.name))
        for found in refused {
            let request = try EngineRequest(encoded: found.values[0].bytes)
            #expect(throws: EngineCodingError.self, "\(found.name)") {
                try EngineReply(encoded: found.values[1].bytes, to: request)
            }
        }
    }

    @Test func everyKeyOfTheTableOfSentencesIsAReplyThatDecodesAndEncodesAgainUnchanged() throws {
        let cases = try Self.cases().filter { $0.values.first?.key == "reply" }
        #expect(cases.map(\.name) == Sentence.allCases.map(\.rawValue))
        for (found, sentence) in zip(cases, Sentence.allCases) {
            let bytes = try #require(found.values.first).bytes
            let isAnAnswer = [.noSolution, .noRealSolution, .everyNumber].contains(sentence)
            let reply = isAnAnswer ? EngineReply.result(EngineResult(sentence)) : .failed(sentence)
            #expect(try EngineReply(encoded: bytes) == reply, "\(sentence)")
            #expect(try EngineReply(encoded: bytes).encoded() == bytes, "\(sentence)")
        }
    }

    @Test func everyKindOfStructureHasACase() {
        var heads: Set<Head> = []
        var constants: Set<Constant> = []
        var kinds: Set<String> = []
        for (_, structure) in StructureCases.all {
            switch structure {
            case .whole(let number): kinds.insert(number.isNegative ? "negative whole" : "whole")
            case .decimal(let number, _): kinds.insert(number.isNegative ? "negative decimal" : "decimal")
            case .name: kinds.insert("name")
            case .constant(let constant): constants.insert(constant)
            case .operation(let head, _): heads.insert(head)
            case .function: kinds.insert("function")
            case .matrix: kinds.insert("matrix")
            }
        }
        #expect(heads == Set(Head.allCases).subtracting(Head.ofAnswers) && constants == Set(Constant.allCases))
        #expect(kinds == ["whole", "negative whole", "decimal", "negative decimal", "name", "function", "matrix"])
    }

    /// The committed file's cases, one a line, each split into its name and
    /// the encoded values after it.
    private static func cases() throws -> [Case] {
        let lines = try EncodingFixture.committed().split(separator: 10).map(Array.init)
        return try lines.filter { $0.starts(with: Array(#"{"name":""#.utf8)) }.map { line in
            var bytes = Array(line.dropFirst(9))
            if bytes.last == UInt8(ascii: ",") { bytes.removeLast() }
            let nameEnd = try #require(bytes.firstIndex(of: UInt8(ascii: "\"")))
            let name = text(bytes[..<nameEnd])
            var position = nameEnd + 1
            var values: [(String, [UInt8])] = []
            while bytes[position] == UInt8(ascii: ",") {
                let keyEnd = try #require(bytes[(position + 2)...].firstIndex(of: UInt8(ascii: "\"")))
                let key = text(bytes[(position + 2)..<keyEnd])
                let end = valueEnd(bytes, from: keyEnd + 2)
                values.append((key, Array(bytes[(keyEnd + 2)..<end])))
                position = end
            }
            #expect(Array(bytes[position...]) == [UInt8(ascii: "}")], "\(name)")
            return Case(name: name, values: values)
        }
    }

    /// The text of a name or a key, which the fixture writes in ASCII.
    private static func text(_ bytes: ArraySlice<UInt8>) -> String {
        String(String.UnicodeScalarView(bytes.map { Unicode.Scalar($0) }))
    }

    /// The offset just after the JSON value that starts at `start`: a list
    /// or an object up to its close, or anything else up to the next `,` or
    /// `}`. A string in the form holds no escape, so a `"` always opens or
    /// closes one.
    private static func valueEnd(_ bytes: [UInt8], from start: Int) -> Int {
        var depth = 0
        var inString = false
        var position = start
        while position < bytes.count {
            let byte = bytes[position]
            if byte == UInt8(ascii: "\"") {
                inString.toggle()
            } else if !inString {
                if byte == UInt8(ascii: "[") || byte == UInt8(ascii: "{") { depth += 1 }
                if byte == UInt8(ascii: "]") || byte == UInt8(ascii: "}") {
                    if depth == 0 { return position }
                    depth -= 1
                    if depth == 0 { return position + 1 }
                }
                if byte == UInt8(ascii: ","), depth == 0 { return position }
            }
            position += 1
        }
        return position
    }
}
