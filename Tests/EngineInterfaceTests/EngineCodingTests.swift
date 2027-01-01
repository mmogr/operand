import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// The encoded form of a request and a reply: what each is written as, that
/// it reads back the same, and that anything not in its one spelling is
/// refused by name.
struct EngineCodingTests {
    private static let nameX = Structure.name(Name("x")!)

    private static func bytes(_ text: String) -> [UInt8] { Array(text.utf8) }

    private func requestRefusal(_ text: String) -> EngineCodingError? {
        do {
            _ = try EngineRequest(encoded: Self.bytes(text))
            return nil
        } catch {
            return error
        }
    }

    private func replyRefusal(_ text: String) -> EngineCodingError? {
        do {
            _ = try EngineReply(encoded: Self.bytes(text))
            return nil
        } catch {
            return error
        }
    }

    @Test func aRequestIsWrittenInItsOneSpellingAndReadsBack() throws {
        let request = EngineRequest(
            operation: .solve, expression: .operation(.equation, [Self.nameX, .whole(WholeNumber(digits: "2")!)]),
            arguments: [Self.nameX])
        let text = #"{"version":6,"operation":"solve","expression":["eq","x",2],"arguments":["x"]}"#
        #expect(try request.encoded() == Self.bytes(text))
        #expect(try EngineRequest(encoded: Self.bytes(text)) == request)
        let none = EngineRequest(operation: .simplify, expression: Self.nameX, arguments: [])
        #expect(
            try none.encoded() == Self.bytes(#"{"version":6,"operation":"simplify","expression":"x","arguments":[]}"#))
        #expect(try EngineRequest(encoded: try none.encoded()) == none)
    }

    @Test func aReplyIsWrittenInItsOneSpellingAndReadsBack() throws {
        let half = Structure.operation(.div, [.whole(WholeNumber(digits: "1")!), .whole(WholeNumber(digits: "2")!)])
        let decimal = Structure.decimal(WholeNumber(digits: "5")!, scale: 1)
        let result = EngineReply.result(
            EngineResult(.init(half), otherForms: [.init(decimal, isApproximate: true)], check: .symbolic))
        let text =
            #"{"version":6,"cases":[{"checked":"symbolically","forms":[{"expression":["div",1,2],"approximate":false},"#
            + #"{"expression":["decimal",5,1],"approximate":true}]}]}"#
        #expect(try result.encoded() == Self.bytes(text))
        #expect(try EngineReply(encoded: Self.bytes(text)) == result)
        let failed = EngineReply.failed(.cannotSolve)
        #expect(try failed.encoded() == Self.bytes(#"{"version":6,"failed":"cannot-solve"}"#))
        #expect(try EngineReply(encoded: try failed.encoded()) == failed)
    }

    @Test func aReplySaysTheKindsOfItsRemarkLastInTheirOrderAndAnyOtherListIsRefused() throws {
        #expect(RemarkCases.all.count == 48 && RemarkCases.ofACase.count == 16)
        let head =
            #"{"version":6,"cases":[{"checked":"symbolically","forms":[{"expression":"x","approximate":false}]"#
            + #","remarks":"#
        for remark in RemarkCases.ofACase {
            let reply = EngineReply.result(EngineResult(.init(Self.nameX), check: .symbolic, remark: remark))
            let kinds = remark.inOrder.map { #""\#($0.rawValue)""# }
            #expect(try reply.encoded() == Self.bytes(head + "[" + kinds.joined(separator: ",") + "]}]}"))
            #expect(try EngineReply(encoded: try reply.encoded()) == reply)
            if kinds.count > 1 {
                let backwards = head + "[" + kinds.reversed().joined(separator: ",") + "]}]}"
                #expect(replyRefusal(backwards) == .unreadable(head.utf8.count))
            }
        }
        for list in [
            #"["Only some."]"#, #"["real-solutions-only","planted"]"#,
            #"["real-solutions-only","real-solutions-only"]"#,
            // No result is both.
            #"["any-whole-number","any-whole-number-except-zero"]"#, #"["every-number-except","real-solutions-only"]"#,
            // What version 3 said in one name.
            #"["any-whole-number-real-solutions-only"]"#,
        ] {
            #expect(replyRefusal(head + list + "}]}") == .unreadable(head.utf8.count), "\(list)")
        }
        // What is said of any whole number is in the form.
        #expect(replyRefusal(head + #"["any-whole-number"]}]}"#) == .casesDoNotFit)
        #expect(replyRefusal(head + "[]}]}") != nil)
        let single = head.replacing("remarks", with: "remark") + #""real-solutions-only"}]}"#
        #expect(replyRefusal(single) != nil)
    }

    @Test func aRequestInAnyOtherSpellingIsRefusedByName() {
        let body = #""operation":"simplify","expression":"x","arguments":[]}"#
        #expect(requestRefusal(#"{"version":7,"# + body) == .unsupportedVersion(7))
        #expect(requestRefusal(#"{"version":2,"# + body) == .unsupportedVersion(2))
        #expect(requestRefusal(#"{"version":01,"# + body) == .unreadable(11))
        #expect(requestRefusal(#"{ "version":6,"# + body) == .unreadable(0))
        #expect(
            requestRefusal(#"{"version":6,"operation":"integral","expression":"x","arguments":[]}"#)
                == .unknownOperation("integral"))
        #expect(requestRefusal(#"{"version":6,"expression":"x","operation":"simplify","arguments":[]}"#) != nil)
        #expect(requestRefusal(#"{"version":6,"operation":"simplify","expression":"x"}"#) != nil)
        #expect(
            requestRefusal(#"{"version":6,"operation":"simplify","expression":007,"arguments":[]}"#)
                == .structure(.notCanonical))
        #expect(requestRefusal(#"{"version":6,"# + body + " ") != nil)
        #expect(requestRefusal(#"{"version":6,"operation":"simplify","expression":"x","arguments":[,]}"#) != nil)
    }

    @Test func aFailureCarriesOnlyAKeyAndAKeyTheTableDoesNotHaveIsReadAsTheGeneralSentence() throws {
        for sentence in Sentence.allCases {
            let bytes = Self.bytes(#"{"version":6,"failed":"\#(sentence.rawValue)"}"#)
            if [.noSolution, .noRealSolution, .everyNumber].contains(sentence) {
                // It is an answer, which a case gives.
                #expect(throws: EngineCodingError.casesDoNotFit) { try EngineReply(encoded: bytes) }
                #expect(throws: EngineCodingError.casesDoNotFit) { try EngineReply.failed(sentence).encoded() }
                continue
            }
            #expect(try EngineReply(encoded: bytes) == .failed(sentence))
            #expect(try EngineReply.failed(sentence).encoded() == bytes)
        }
        let messages = [
            "ValueError: math domain error.", "Traceback (most recent call last): ZeroDivisionError.",
            "AttributeError: 'Mul' object has no attribute 'is_Integer'.", "There is no solution.",
        ]
        for message in messages {
            let reply = try EngineReply(encoded: Self.bytes(#"{"version":6,"failed":"\#(message)"}"#))
            #expect(reply == .failed(.couldNotDoThis), "\(message)")
        }
    }

    @Test func aRequestWithoutAnArgumentForEachParameterIsNeitherWrittenNorRead() {
        #expect(throws: EngineCodingError.argumentsDoNotFit) {
            try EngineRequest(operation: .solve, expression: Self.nameX, arguments: []).encoded()
        }
        #expect(
            requestRefusal(#"{"version":6,"operation":"solve","expression":"x","arguments":[]}"#) == .argumentsDoNotFit)
        #expect(
            requestRefusal(#"{"version":6,"operation":"simplify","expression":"x","arguments":["x"]}"#)
                == .argumentsDoNotFit)
        for arguments in [#""x""#, #""x",2,3"#] {
            let request = #"{"version":6,"operation":"substitute","expression":"x","arguments":[\#(arguments)]}"#
            #expect(requestRefusal(request) == .argumentsDoNotFit, "\(arguments)")
        }
        #expect(
            requestRefusal(#"{"version":6,"operation":"partial-fractions","expression":"x","arguments":[]}"#)
                == .argumentsDoNotFit)
    }

    @Test func aRequestForOtherFormsIsWrittenInItsOneSpellingAndReadsBack() throws {
        let request = FormsRequest(Self.nameX)
        #expect(try request.encoded() == Self.bytes(#"{"version":6,"forms":"x"}"#))
        #expect(try FormsRequest(encoded: try request.encoded()) == request)
        for text in [#"{"version":6,"forms":"x" }"#, #"{"version":6,"forms":"x","arguments":[]}"#, #"{"forms":"x"}"#] {
            #expect(throws: EngineCodingError.self, "\(text)") { try FormsRequest(encoded: Self.bytes(text)) }
        }
        #expect(throws: EngineCodingError.unsupportedVersion(2)) {
            try FormsRequest(encoded: Self.bytes(#"{"version":2,"forms":"x"}"#))
        }
    }

    @Test func aReplyInAnyOtherSpellingIsRefusedByName() {
        #expect(replyRefusal(#"{"version":6,"failed":"A \"quoted\" word."}"#) != nil)
        #expect(replyRefusal(#"{"version":6,"failed":"no-solution","text":"There is no solution."}"#) != nil)
        let one = #"{"expression":1,"approximate":false}"#
        #expect(replyRefusal(#"{"version":6,"cases":[{"checked":"no","forms":[\#(one)]}]}"#) == nil)
        #expect(replyRefusal(#"{"version":6,"cases":[{"checked":"no","forms":[]}]}"#) != nil)
        #expect(replyRefusal(#"{"version":6,"cases":[{"checked":"no","forms":[{"expression":1}]}]}"#) != nil)
        #expect(replyRefusal(#"{"version":6,"cases":[{"forms":[\#(one)],"checked":"no"}]}"#) != nil)
        #expect(replyRefusal(#"{"version":6,"cases":[{"checked":"no","forms":[\#(one)]}] }"#) != nil)
        // How a result was checked is one of three words, and no longer a flag.
        let (form, end) = (#"{"version":6,"cases":[{"checked":"#, #","forms":[\#(one)]}]}"#)
        #expect(replyRefusal(form + "true" + end) == .unreadable(form.utf8.count))
        #expect(replyRefusal(form + #""roughly""# + end) == .unreadable(form.utf8.count))
        for check in EngineResult.Check.allCases {
            let reply = try? EngineReply(encoded: Self.bytes(form + #""\#(check.rawValue)""# + end))
            #expect(reply == .result(EngineResult(.init(.whole(WholeNumber(digits: "1")!)), check: check)))
        }
        #expect(replyRefusal(#"{"version":5,"failed":"cannot-solve"}"#) == .unsupportedVersion(5))
        #expect(replyRefusal(#"{"version":1,"failed":"no-solution"}"#) == .unsupportedVersion(1))
        #expect(replyRefusal(#"{"version":7,"failed":"There is no solution."}"#) == .unsupportedVersion(7))
        #expect(replyRefusal(#"{"version":2,"failed":"no-solution"}"#) == .unsupportedVersion(2))
    }

    @Test func aStructurePastItsBoundsIsNeitherWrittenNorRead() {
        var deep = Self.nameX
        for _ in 0..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        #expect(throws: EngineCodingError.structure(.tooDeep)) {
            try EngineRequest(operation: .simplify, expression: deep, arguments: []).encoded()
        }
        let nested =
            String(repeating: #"["abs","#, count: Structure.maximumDepth) + #""x""#
            + String(repeating: "]", count: Structure.maximumDepth)
        let text = #"{"version":6,"operation":"simplify","expression":"# + nested + #","arguments":[]}"#
        #expect(requestRefusal(text) == .structure(.tooDeep))
        let wide = Structure.whole(
            WholeNumber(digits: String(repeating: "7", count: EngineCoding.maximumEncodedBytes))!)
        #expect(throws: EngineCodingError.self) {
            try EngineRequest(operation: .simplify, expression: wide, arguments: []).encoded()
        }
        let long = Array(repeating: UInt8(ascii: " "), count: EngineCoding.maximumEncodedBytes + 1)
        #expect(throws: EngineCodingError.tooManyBytes(long.count)) { try EngineRequest(encoded: long) }
        #expect(throws: EngineCodingError.tooManyBytes(long.count)) { try EngineReply(encoded: long) }
    }
}
