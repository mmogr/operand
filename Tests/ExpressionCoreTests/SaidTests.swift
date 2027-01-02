import TestSupport
import Testing

@testable import ExpressionCore

/// What is said beside or beneath a line is worded in one place, `Said`, short
/// and in the words of the maths.
struct SaidTests {
    private static let files = ["Said.swift", "SaidOfPlots.swift"]

    /// The words of a sentence in the source: a literal that ends in a full stop.
    private static func sentences(in path: String) throws -> [String] {
        let text = try #require(String(bytes: try CommittedFile.bytes(path), encoding: .utf8))
        return text.split(separator: "\n").filter { !$0.drop { $0 == " " }.hasPrefix("//") }.flatMap { row in
            row.matches(of: /"([^"]*[A-Za-z0-9)]\.)"/).map { String($0.output.1) }.filter { $0.contains(" ") }
        }
    }

    /// The modules that work out what a line says have no words of their own but
    /// those about the worksheet's file.
    @Test func theSentencesOfALineAreInOnePlace() throws {
        for module in ["ExpressionCore", "Operations", "EngineInterface", "Worksheet"] {
            for file in try CommittedFile.names(in: "Sources/\(module)")
            where file.hasSuffix(".swift") && !(Self.files + ["SavedForm.swift"]).contains(file) {
                #expect(try Self.sentences(in: "Sources/\(module)/\(file)").isEmpty, "\(file)")
            }
        }
    }

    @Test func eachSentenceIsShortAndNamesNoPartOfTheApp() throws {
        let said = try Self.files.flatMap { try Self.sentences(in: "Sources/ExpressionCore/\($0)") }
        #expect(said.count > 100)
        // With the names put in, each of a letter.
        for sentence in said.map({ $0.replacing(/\\\((?:[^()]|\([^()]*\))*\)/, with: "a") }) {
            #expect(sentence.count <= Said.maximumLength, "\(sentence)")
            for word in ["engine", "badge", "keypad", "template", "operator", "slider", "refused", "parameter"] {
                #expect(!sentence.lowercased().contains(word), "\(sentence)")
            }
        }
        #expect(!said.contains { $0.contains("—") })
    }
}
