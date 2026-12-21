import Testing

@testable import ExpressionCore

/// One tree has one sequence of bytes, and the reader takes only that one:
/// every other spelling of the same JSON is refused as not canonical.
struct CanonicalFormTests {
    private func refusal(_ text: String) -> TreeDecodingError? {
        refusal(Array(text.utf8))
    }

    private func refusal(_ bytes: [UInt8]) -> TreeDecodingError? {
        do {
            _ = try ExpressionTree(encoded: bytes)
            return nil
        } catch {
            return error
        }
    }

    @Test func aTreeIsWrittenOneWay() throws {
        let tree = try TreeNotation.tree("@root(;θ)+@int(1;2;@sin(x);x)π")
        let written =
            #"{"version":1,"root":[{"id":1,"kind":"root","index":[],"radicand":[{"id":2,"kind":"name","name":"θ"}]},"#
            + #"{"id":3,"kind":"plus"},{"id":4,"kind":"integral","lowerLimit":[{"id":5,"kind":"digit","digit":1}],"#
            + #""upperLimit":[{"id":6,"kind":"digit","digit":2}],"integrand":[{"id":7,"kind":"function","name":"sin","#
            + #""argument":[{"id":8,"kind":"name","name":"x"}]}],"variable":[{"id":9,"kind":"name","name":"x"}]},"#
            + #"{"id":10,"kind":"constant","constant":"pi"}]}"#
        #expect(tree.encoded == Array(written.utf8))
        #expect(try ExpressionTree(encoded: Array(written.utf8)) == tree)
    }

    @Test func aDuplicateKeyIsRefused() {
        for text in [
            #"{"version":1,"version":2,"root":[]}"#, #"{"version":1,"root":[],"root":[]}"#,
            #"{"version":1,"root":[{"id":1,"id":2,"kind":"plus"}]}"#,
            #"{"version":1,"root":[{"id":1,"kind":"digit","digit":7,"digit":8}]}"#,
            #"{"version":1,"root":[{"id":1,"kind":"brackets","contents":[],"contents":[]}]}"#,
        ] {
            #expect(refusal(text) == .notCanonical, "\(text)")
        }
    }

    @Test func anotherSpellingOfTheSameJSONIsRefused() {
        for text in [
            #"{"version":1,"root":[],}"#, #"{"version":1.0,"root":[]}"#, #"{"version":1e0,"root":[]}"#,
            #"{"version":1,"root":[{"id":1.0,"kind":"plus"}]}"#,
            #"{"version":1,"root":[{"id":1,"kind":"digit","digit":7.0}]}"#,
            #" {"version":1,"root":[]}"#, #"{"version":1,"root":[]}"# + "\n", #"{"version": 1,"root":[]}"#,
            #"{"root":[],"version":1}"#, #"{"version":1,"root":[{"kind":"plus","id":1}]}"#,
            #"{"version":1,"root":[{"id":1,"kind":"name","name":"\u0078"}]}"#,
            #"{"version":1,"root":[{"id":1,"kind":"plu\u0073"}]}"#,
        ] {
            #expect(refusal(text) == .notCanonical, "\(text)")
        }
        #expect(refusal(#"{"version":1,"root":[{"id":01,"kind":"plus"}]}"#) == .unreadable)
    }

    @Test func anEncodingOtherThanUTF8IsRefused() {
        let text = #"{"version":1,"root":[]}"#
        let bigEndian: [UInt8] = [0xFE, 0xFF] + text.utf16.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xFF)] }
        let littleEndian: [UInt8] = [0xFF, 0xFE] + text.utf16.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] }
        let marked: [UInt8] = [0xEF, 0xBB, 0xBF] + Array(text.utf8)
        for bytes in [bigEndian, littleEndian, marked] {
            #expect(refusal(bytes) == .notCanonical)
        }
        #expect(refusal(Array(text.utf8)) == nil)
    }
}
