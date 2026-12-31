import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A system, and a chain, in a saved worksheet: version 9 alone writes them.
struct SavedSystemTests {
    static let path = "fixtures/worksheet-version-9.json"

    /// It holds a system, one with a blank row, a chain, and a function defined
    /// with `=`, with all that the versions before it have.
    @Test func theVersionNineFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try CommittedFile.bytes(Self.path)
        let worksheet = try await SavedExample.worksheet(asIn: 9)
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
        let lines = read.lines.suffix(4).map(\.expression)
        #expect(lines[0].firstRelation.map { lines[0].root.nodes[$0].kind } == .defines)
        #expect(lines[1].holdsASystemOrAChain && !lines[1].holdsASystem)
        #expect(lines[2].root.system != nil && (try? lines[2].read()) != nil)
        #expect(lines[3].root.system?.rows.rows[0].nodes.isEmpty == true)
    }

    /// The version a worksheet with `expression` typed last is saved in.
    private func version(of worksheet: Worksheet) throws -> Int? {
        SavedExample.text(try worksheet.saved()).wholeMatch(of: /\{"version":([0-9]+),.*/).flatMap { Int($0.1) }
    }

    /// Every earlier file reads and is written as it was; with a chain or a system
    /// typed it is version 9, and without it again what it was.
    @Test func onlyAWorksheetThatHoldsAChainOrASystemIsWrittenInVersionNine() async throws {
        for earlier in 4...8 {
            let committed = try CommittedFile.bytes("fixtures/worksheet-version-\(earlier).json")
            let worksheet = try Worksheet(saved: committed)
            #expect(try worksheet.saved() == committed, "\(earlier)")
            for expression in [#"["lt",["lt",1,"x"],3]"#, SavedExample.system] {
                let typed = try await worksheet.typing(expression)
                #expect(try version(of: typed) == 9, "\(earlier) \(expression)")
                let line = try #require(typed.lines.last)
                let without = try typed.applying(.removeLine(line.id))
                #expect(try version(of: without) == earlier, "\(earlier) \(expression)")
                #expect(try Worksheet(saved: typed.saved()).lines.last?.expression == line.expression)
            }
        }
    }

    /// A file that says it is an earlier version and holds a system is damaged, as no
    /// app wrote one. A chain is of kinds an earlier version has, and its app kept
    /// one as a line that does not read, so it is opened, and reads.
    @Test func anEarlierVersionHoldsNoSystemAndAChainInOneIsOpened() async throws {
        let system = SavedExample.text(try await Worksheet().typing(SavedExample.system).saved())
        let chain = SavedExample.text(try await Worksheet().typing(#"["lt",["lt",1,"x"],3]"#).saved())
        for earlier in 1...8 {
            let start = #"{"version":\#(earlier),"#
            let held = SavedExample.bytes(system.replacing(#"{"version":9,"#, with: start))
            #expect(SavedExample.refusal(held) == "unreadable", "\(earlier)")
            let planted = SavedExample.bytes(chain.replacing(#"{"version":9,"#, with: start))
            #expect(SavedExample.refusal(planted) == (earlier < 6 ? "unreadable" : "read"), "\(earlier)")
            guard earlier >= 6 else { continue }
            let read = try Worksheet(saved: planted)
            #expect(read.lines[0].state == .asTyped)
            #expect(SavedExample.text(try read.saved()) == chain)
        }
    }

    /// A row that says what no row may is a line that does not read, and the rest of
    /// the worksheet is not lost with it.
    @Test func aRowThatDefinesIsHeldAndTheWorksheetIsOpened() async throws {
        let saved = SavedExample.text(try await Worksheet().typing(SavedExample.system, "7").saved())
        let planted = saved.replacing(#""kind":"equals""#, with: #""kind":"defines""#)
        #expect(planted != saved)
        let read = try Worksheet(saved: SavedExample.bytes(planted))
        #expect(read.lines[0].state.sentence?.hasPrefix("Nothing is defined beside a brace.") == true)
        #expect(read.lines[1].state.sentence == nil)
        #expect(SavedExample.text(try read.saved()) == planted)
    }
}
