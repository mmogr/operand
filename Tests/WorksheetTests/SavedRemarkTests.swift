import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// What is said beside an answer in a saved worksheet: one name for all of it
/// before version 7, and each kind by itself from then on.
struct SavedRemarkTests {
    /// The app wrote this file before a remark was a set of kinds: 11 equations,
    /// each with the line that solves it, whose replies are the engine's.
    private static func before() throws -> [UInt8] {
        try CommittedFile.bytes("fixtures/worksheet-version-4-remarks.json")
    }

    @Test func aWorksheetSavedBeforeARemarkWasASetSaysTheSameSentences() async throws {
        let realOnly = "Only the real solutions are listed. There may be complex ones."
        let worksheet = await Settling.natively(try Worksheet(saved: try Self.before()))
        #expect(worksheet.asking.isEmpty)
        let solved = worksheet.lines.filter { $0.origin != nil }
        let letter = try #require(Name("k"))
        #expect(
            solved.map { $0.state.remark.text(wholeNumber: letter) } == [
                realOnly, "Every number except", "Here k is any whole number.",
                "Here k is any whole number. \(realOnly)", "Here k is any whole number except 0.",
                "Here k is any whole number except 0. \(realOnly)",
                "A value that makes the equation divide by 0 is not a solution.",
                "A value that needs a square root to be negative is not a solution.",
                "A value that makes the equation divide by 0, or needs a square root to be negative, "
                    + "is not a solution.",
                "There are other solutions, which are not listed.",
                "There are other solutions, which are not listed. "
                    + "A value that makes the equation divide by 0 is not a solution.",
            ])
        #expect(solved.filter(\.state.remark.leads).map(\.id) == [solved[1].id])
    }

    /// So an app that knows no later version opens it.
    @Test func aWorksheetWhoseEveryRemarkHasANameIsSavedAsItWas() async throws {
        let bytes = try Self.before()
        let read = try Worksheet(saved: bytes)
        #expect(try read.saved() == bytes)
        #expect(try await Settling.natively(read).saved() == bytes)
    }

    @Test func theVersionSevenFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try CommittedFile.bytes("fixtures/worksheet-version-7.json")
        let worksheet = try await SavedExample.worksheet(asIn: 7)
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
        #expect(read.lines[8].state.remark == SavedExample.unnamed)
    }

    /// Every remark there can be is read back. Only one that had no name makes
    /// its worksheet version 7, whose other remarks are then written by their
    /// kinds too.
    @Test func onlyAWorksheetWithARemarkThatHadNoNameIsWrittenInVersionSeven() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",8]"#, #"["sqrt",3]"#)
        var named = 0
        for remark in RemarkCases.all {
            var worksheet = typed
            for (line, said) in zip(typed.lines, [remark, [.realSolutionsOnly]]) {
                guard case .waiting(let request) = line.state else {
                    Issue.record("the line does not ask the engine")
                    return
                }
                // What is said of a whole number is said of one that is there.
                let isOfAFamily = !said.kinds.isDisjoint(with: [.anyWholeNumber, .anyWholeNumberButZero])
                let form = EngineResult.Form(
                    try Typed.structure(isOfAFamily ? #"["eq","x",["constant","whole-number"]]"# : #"["eq","x",3]"#))
                worksheet = worksheet.answering(
                    line.id, request, with: .result(EngineResult(form, check: .symbolic, remark: said)))
            }
            let saved = SavedExample.text(try worksheet.saved())
            let isNamed = saved.hasPrefix(#"{"version":4,"#)
            named += isNamed ? 1 : 0
            #expect(isNamed || saved.hasPrefix(#"{"version":7,"#))
            #expect(saved.contains(#""remark":"real-solutions-only""#) == isNamed)
            #expect(saved.contains(#""remarks":["real-solutions-only"]"#) != isNamed)
            #expect(try Worksheet(saved: SavedExample.bytes(saved)).lines.map(\.state) == worksheet.lines.map(\.state))
        }
        #expect(named == 11)
    }

    /// The way another version writes a remark, a kind there is none of, or two
    /// that contradict one another, let the answer go, and its line asks again.
    @Test func aRemarkItsVersionDoesNotWriteIsLetGoAndTheLineAsksAgain() async throws {
        let four = SavedExample.text(try Self.before())
        let seven = SavedExample.text(try await SavedExample.worksheet(asIn: 7).saved())
        let list = #""remarks":\#(SavedExample.unnamed.encoded)"#
        #expect(seven.contains(list))
        for (text, written, planted) in [
            (four, #""remark":"real-solutions-only""#, #""remarks":["real-solutions-only"]"#),
            (four, #""remark":"real-solutions-only""#, #""remark":"planted""#),
            (seven, list, #""remark":"real-solutions-only""#), (seven, list, #""remarks":["planted"]"#),
            (seven, list, #""remarks":[]"#), (seven, list, #""remarks":["real-solutions-only""#),
            (seven, list, #""remarks":["not-where-a-root-is-negative","real-solutions-only"]"#),
            (seven, list, #""remarks":["any-whole-number","any-whole-number-except-zero"]"#),
        ] {
            let worksheet = try Worksheet(saved: SavedExample.bytes(text))
            let changed = text.replacing(written, with: planted)
            guard let read = try? Worksheet(saved: SavedExample.bytes(changed)) else {
                // An answer whose brackets do not close is a damaged file.
                #expect(planted.hasSuffix(#"only""#) && planted.contains("["), "\(planted)")
                continue
            }
            #expect(read.asking.count == worksheet.asking.count + 1, "\(planted)")
        }
    }
}
