import Foundation
import TestSupport
import Testing

@testable import ExpressionCore

/// The structure's encoded form, held to `fixtures/structures.tsv`: every
/// expression of the engine trial's requests and every head, constant and
/// kind of number, each read and written back byte for byte.
struct StructureCodingTests {
    /// The encoded form of the structure `expression` spells.
    static func wrapped(_ expression: String) -> [UInt8] {
        Array(#"{"version":1,"expression":\#(expression)}"#.utf8)
    }

    static func cases() throws -> [(name: String, bytes: [UInt8])] {
        try TreeFixture.bytes(of: "structures.tsv").split(separator: UInt8(ascii: "\n")).map { line in
            let parts = line.split(separator: UInt8(ascii: "\t"), maxSplits: 1)
            return (String(bytes: parts[0], encoding: .utf8) ?? "", Array(parts[1]))
        }
    }

    @Test func everyCaseReadsAndWritesBackByteForByte() throws {
        var heads: Set<String> = []
        var constants: Set<Constant> = []
        for (name, bytes) in try Self.cases() {
            let structure = try Structure(encoded: bytes)
            #expect(try structure.encoded() == bytes, "\(name)")
            var pending = [structure]
            while let next = pending.popLast() {
                switch next {
                case .operation(let head, let children):
                    heads.insert(head.rawValue)
                    pending += children
                case .function(_, let arguments): pending += arguments
                case .matrix(let rows): pending += rows.flatMap { $0 }
                case .constant(let constant): constants.insert(constant)
                case .whole, .decimal, .name: break
                }
            }
        }
        // Those of an answer alone are read as heads nowhere else.
        #expect(Set(Head.allCases.map(\.rawValue)).subtracting(heads) == Set(Head.ofAnswers.map(\.rawValue)))
        #expect(Set(Constant.allCases) == constants)
    }

    @Test func everyCaseFromTheTrialIsInTheTrialsFile() throws {
        let trial = try TreeFixture.bytes(of: "trial.json").filter { ![9, 10, 13, 32].contains($0) }
        var found = 0
        let prefix = Array(#"{"version":1,"expression":"#.utf8)
        for (name, bytes) in try Self.cases() where name.contains(": ") {
            #expect(bytes.starts(with: prefix) && bytes.last == UInt8(ascii: "}"), "\(name)")
            #expect(trial.firstRange(of: Array(bytes.dropFirst(prefix.count).dropLast())) != nil, "\(name)")
            found += 1
        }
        #expect(found == 88)
    }

    @Test func anExpressionInsideALargerDocumentIsReadToItsEndInItsOneSpelling() throws {
        let structure = try Structure(encoded: Self.wrapped(#"["add","x",1]"#))
        #expect(try structure.encodedExpression() == Array(#"["add","x",1]"#.utf8))
        let document = Array(#"{"a":["add","x",1],"b":2}"#.utf8)
        let (read, end) = try Structure.decodeExpression(in: document, at: 5)
        #expect(read == structure && end == 18)
        #expect(throws: StructureCodingError.notCanonical) {
            try Structure.decodeExpression(in: Array(#"[007]"#.utf8), at: 1)
        }
    }

    @Test func aWholeNumberOfAnyLengthIsHeldDigitForDigit() throws {
        let digits = String(repeating: "9", count: 5_000)
        let structure = try Structure(encoded: Self.wrapped(digits))
        #expect(structure == .whole(WholeNumber(digits: digits)!))
        #expect(
            try Structure(encoded: Self.wrapped("-\(digits)")) == .whole(WholeNumber(digits: digits, isNegative: true)!)
        )
    }

    private func refusal(_ text: String) -> StructureCodingError? {
        do {
            _ = try Structure(encoded: Self.wrapped(text))
            return nil
        } catch {
            return error
        }
    }

    @Test func whatTheFormDoesNotHaveIsRefusedByName() {
        #expect(refusal(#"["add","x"]"#) == .wrongCount("add"))
        #expect(refusal(#"["div","x",1,2]"#) == .wrongCount("div"))
        #expect(refusal(#"["integral","x","x",0]"#) == .wrongCount("integral"))
        #expect(refusal(#"["sin"]"#) == .wrongCount("sin"))
        #expect(refusal(#"["constant","tau"]"#) == .unknownConstant("tau"))
        #expect(refusal(#""x1""#) == .invalidName("x1"))
        #expect(refusal(#"["f1","x"]"#) == .invalidName("f1"))
        #expect(refusal(#"["decimal",5,-1]"#) == .malformed("decimal"))
        #expect(refusal(#"["matrix",[1,2],[3]]"#) == .malformed("matrix"))
        #expect(refusal(#"["matrix"]"#) == .malformed("matrix"))
    }

    @Test func anotherSpellingIsRefused() {
        for text in ["007", "-0", "1.5", "1e3", #"["add","x",1] "#] {
            #expect(refusal(text) == .notCanonical, "\(text)")
        }
        for text in [
            #"["add", "x", 1]"#, " 1", "+1", #"["add","x",1,]"#, #""\u0078""#, "[]", "", "[1]", "true", #""x"#,
        ] {
            #expect(refusal(text).map { if case .unreadable = $0 { true } else { false } } == true, "\(text)")
        }
    }

    @Test func aStructureBeyondABoundIsRefusedBeforeItIsBuilt() {
        let deep =
            String(repeating: #"["abs","#, count: Structure.maximumDepth) + "1"
            + String(repeating: "]", count: Structure.maximumDepth)
        #expect(refusal(deep) == .tooDeep)
        let fits =
            String(repeating: #"["abs","#, count: Structure.maximumDepth - 1) + "1"
            + String(repeating: "]", count: Structure.maximumDepth - 1)
        #expect(refusal(fits) == nil)
        let long = #"["add""# + String(repeating: ",1", count: Structure.maximumNodes) + "]"
        #expect(refusal(long) == .tooManyNodes)
        let wide = [UInt8](repeating: UInt8(ascii: "1"), count: Structure.maximumEncodedBytes + 1)
        #expect(throws: StructureCodingError.tooManyBytes(Structure.maximumEncodedBytes + 1)) {
            try Structure(encoded: wide)
        }
        let built = (1...Structure.maximumDepth).reduce(Structure.whole(WholeNumber(digits: "1")!)) { inner, _ in
            .operation(.abs, [inner])
        }
        #expect(throws: StructureCodingError.tooDeep) { try built.encoded() }
    }

    @Test func anotherVersionIsRefusedBeforeTheExpressionIsRead() {
        #expect(throws: StructureCodingError.unsupportedVersion(2)) {
            try Structure(encoded: Array(#"{"version":2,"expression":["matrix"]}"#.utf8))
        }
        #expect(throws: StructureCodingError.unreadable(0)) { try Structure(encoded: Array("1".utf8)) }
        #expect(throws: StructureCodingError.notCanonical) {
            try Structure(encoded: Array(#"{"version":1,"expression":1}}"#.utf8))
        }
    }

    /// `free`, `where` and `ne` are names a person may give a function. Outside an answer
    /// they are that, and in one where nothing else could be meant, and the head with a
    /// hyphen is nothing.
    @Test func whatStandsInAnAnswerAloneIsAFunctionsNameAnywhereElse() throws {
        let (one, name) = (Structure.whole(WholeNumber(digits: "1")!), Structure.name(Name("x")!))
        let statement = Structure.operation(.notEqual, [name, one])
        let answer = Structure.operation(
            .holding, [.operation(.add, [.operation(.free, [one]), .operation(.anyWhole, [one])]), statement])
        let bytes = try answer.encodedExpression()
        #expect(try Structure.decodeExpression(in: bytes, at: 0, ofAnAnswer: true) == (answer, bytes.count))
        #expect(throws: StructureCodingError.invalidName("whole-number")) {
            try Structure.decodeExpression(in: bytes, at: 0)
        }
        for head in Head.ofAnswers {
            #expect(throws: WritingRefusal.onlyInAnAnswer, "\(head)") {
                try ExpressionTree(
                    writing: .operation(head, head.takes(1) ? [one] : [name, one]), ids: IdentitySource())
            }
            guard let called = Name(head.rawValue) else { continue }
            // Of a letter each is a function in an answer too, as `where` is of what is no statement.
            for function in [
                Structure.function(called, [name]), .function(called, [name, one]),
                .function(called, [name, name, one]),
            ] {
                let bytes = try function.encodedExpression()
                for ofAnAnswer in [false, true] {
                    #expect(
                        try Structure.decodeExpression(in: bytes, at: 0, ofAnAnswer: ofAnAnswer).structure == function)
                }
                #expect(try ExpressionTree(writing: function, ids: IdentitySource()).read() == function)
            }
        }
        #expect(Structure.function(Name("ne")!, [name, one]).asAStatement == statement && name.asAStatement == nil)
    }

    @Test func aDeepStructureIsReadAndWrittenOnASmallStack() throws {
        let fits =
            String(repeating: #"["sin","#, count: Structure.maximumDepth - 1) + "1"
            + String(repeating: "]", count: Structure.maximumDepth - 1)
        let bytes = Self.wrapped(fits)
        #expect(SmallStack.run { (try? Structure(encoded: bytes).encoded()) == bytes })
        let tooDeep = Self.wrapped(
            String(repeating: "[\"sin\",", count: 900) + "1" + String(repeating: "]", count: 900))
        #expect(SmallStack.run { (try? Structure(encoded: tooDeep)) == nil })
    }
}
