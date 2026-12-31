import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A file that is not a worksheet of a version this reader reads is
/// refused whole with a sentence, in time bounded by its bytes, never
/// trapping and never read as something close to it.
struct SavedFormRefusalTests {
    @Test func aNewerVersionIsRefusedWithASentenceBeforeAnythingElseInItIsRead() async throws {
        let bytes = SavedExample.bytes(#"{"version":10,"anything":[}"#)
        let copy = bytes
        #expect(throws: SavedFormRefusal.newerVersion(10)) { try Worksheet(saved: bytes) }
        #expect(bytes == copy)
        #expect(
            SavedFormRefusal.newerVersion(2).sentence
                == "This worksheet was saved by a newer version of the app, so it is not opened.")
    }

    @Test func everyShorterPrefixOfTheFixtureIsRefused() async throws {
        let committed = try SavedExample.committed()
        for count in 0..<committed.count {
            #expect(throws: SavedFormRefusal.self, "\(count)") { try Worksheet(saved: Array(committed.prefix(count))) }
        }
    }

    @Test func aFileOverTheBoundIsRefusedBeforeItIsRead() async throws {
        // The bound is checked first, so not even the version is read.
        for version in ["1", "2", "3", "4", "planted"] {
            let bytes =
                SavedExample.bytes(#"{"version":\#(version),"#)
                + Array(repeating: 32, count: SavedForm.maximumEncodedBytes)
            #expect(throws: SavedFormRefusal.tooManyBytes(bytes.count)) { try Worksheet(saved: bytes) }
        }
        #expect(SavedFormRefusal.tooManyBytes(0).sentence == "This worksheet is too large to save or open.")
    }

    @Test func anotherVersionSpellingOrIdentityIsRefusedByName() async throws {
        let saved = SavedExample.text(try await Worksheet().typing("1").saved())
        let tree = #"{"version":1,"root":[{"id":1,"kind":"digit","digit":1}]}"#
        #expect(
            saved == #"{"version":4,"next":3,"sections":[{"id":1,"title":"","lines":[{"id":2,"tree":"# + tree + "}]}]}")
        let refused: [(String, String)] = [
            (#"{"version":0,"#, "unreadable"), (#"{"version":01,"#, "unreadable"), (#"{"version":-1,"#, "unreadable"),
            (#"{"version":1.0,"#, "unreadable"), (#"{ "version":1,"#, "unreadable"),
            (#"{"next":3,"version":1}"#, "unreadable"), (#"{"version":1,"next":3,"sections":[]}"#, "unreadable"),
            (saved.replacing(#""id":2,"tree""#, with: #""id":1,"tree""#), "identities"),
            (saved.replacing(#""id":2,"tree""#, with: #""id":3,"tree""#), "identities"),
            (saved.replacing(#""next":3"#, with: #""next":0"#), "unreadable"),
            (saved.replacing(#""next":3"#, with: #""next":99999999999"#), "unreadable"),
            (saved.replacing(#""title":"""#, with: "\"title\":\"\u{1}\""), "unreadable"),
            (saved.replacing(#""title":"""#, with: #""title":"\n""#), "unreadable"),
            (saved.replacing(#""title":"""#, with: #""title":"\""#), "unreadable"),
            (saved.replacing(#""title":"""#, with: "\"title\":\"\u{2028}\""), "unreadable"),
            (
                saved.replacing(#""title":"""#, with: "\"title\":\"\(String(repeating: "a", count: 101))\""),
                "unreadable"
            ),
            (saved.replacing(#""kind":"digit","digit":1"#, with: #""kind":"planted""#), "tree"),
            (saved.replacing(#"{"version":1,"root""#, with: #"{"version":2,"root""#), "tree"),
            (saved.replacing(#""digit":1}"#, with: #""digit":1 }"#), "tree"),
            (saved + " ", "unreadable"),
        ]
        for (text, kind) in refused {
            #expect(text != saved)
            #expect(SavedExample.refusal(SavedExample.bytes(text)) == kind, "\(text)")
        }
        var invalid = SavedExample.bytes(saved)
        invalid.insert(0xFF, at: SavedExample.bytes(#"{"version":1,"next":3,"sections":[{"id":1,"title":""#).count)
        #expect(SavedExample.refusal(invalid) == "unreadable")
        let titled = try Worksheet().applying(.retitleSection(SectionID(1), title: #"a "b" \ c"#))
        #expect(SavedExample.text(try titled.saved()).contains(#""title":"a \"b\" \\ c""#))
    }

    @Test func anOriginOfAnotherOperationSourceOrCountOfArgumentsIsRefused() async throws {
        let saved = SavedExample.text(try await Worksheet().typing("1").saved())
        let refused = [
            saved.replacing(
                "]}}]}]}", with: #"]},"origin":{"operation":"planted","arguments":[],"source":2}}]}]}"#),
            saved.replacing("]}}]}]}", with: #"]},"origin":{"operation":"expand","arguments":[],"source":3}}]}]}"#),
            saved.replacing(
                "]}}]}]}", with: #"]},"origin":{"operation":"expand","arguments":["x"],"source":2}}]}]}"#),
            saved.replacing("]}}]}]}", with: #"]},"origin":{"operation":"solve","arguments":[],"source":2}}]}]}"#),
            saved.replacing(
                "]}}]}]}", with: #"]},"origin":{"operation":"solve","arguments":["x","y"],"source":2}}]}]}"#),
        ]
        for text in refused {
            #expect(text != saved)
            #expect(SavedExample.refusal(SavedExample.bytes(text)) == "unreadable", "\(text)")
        }
        let origin = saved.replacing(
            "]}}]}]}", with: #"]},"origin":{"operation":"expand","arguments":[],"source":2}}]}]}"#)
        #expect(SavedExample.refusal(SavedExample.bytes(origin)) == "read")
    }

    @Test func anOriginWithMoreArgumentsThanItsOperationTakesIsRefusedWithoutReadingThem() async throws {
        let saved = SavedExample.text(try await Worksheet().typing("1").saved())
        let start = SavedExample.bytes(
            saved.replacing("]}}]}]}", with: #"]},"origin":{"operation":"expand","arguments":["#))
        let many = Array(repeating: SavedExample.bytes("1,"), count: 2_000_000).joined()
        var file = start
        file += many
        file += SavedExample.bytes(#"1],"source":2}}]}]}"#)
        #expect(file.count < SavedForm.maximumEncodedBytes)
        // Expand takes none, so it is refused where the first one starts.
        let refusing = ProcessorTime.ofThread {
            #expect(throws: SavedFormRefusal.unreadable(start.count)) { try Worksheet(saved: file) }
        }
        // And in less of the processor's time than a hundredth of the
        // arguments take to read.
        let reading = try ProcessorTime.ofThread {
            var position = start.count
            for _ in 0..<20_000 { position = try Structure.decodeExpression(in: file, at: position).1 + 1 }
        }
        #expect(refusing < reading)
    }

    @Test func aWorksheetAtTheBoundsIsSavedAndReadAndOnePastThemIsRefused() async throws {
        var worksheet = Worksheet()
        worksheet.sections = (1...Worksheet.maximumSections).map { Section(id: SectionID($0), title: "", lines: []) }
        worksheet.sections[0].lines = (0..<Worksheet.maximumLines).map {
            Line(id: LineID(Worksheet.maximumSections + 1 + $0), expression: .empty, origin: nil)
        }
        worksheet.nextIdentity = Worksheet.maximumSections + Worksheet.maximumLines + 1
        let saved = try worksheet.saved()
        #expect(try Worksheet(saved: saved) == worksheet.worked())
        var more = worksheet
        more.nextIdentity += 1
        more.sections[1].lines = [Line(id: LineID(more.nextIdentity - 1), expression: .empty, origin: nil)]
        #expect(throws: SavedFormRefusal.self) { try Worksheet(saved: try more.saved()) }
        var sections = worksheet
        sections.sections.append(Section(id: SectionID(sections.nextIdentity), title: "", lines: []))
        sections.nextIdentity += 1
        #expect(throws: SavedFormRefusal.self) { try Worksheet(saved: try sections.saved()) }
    }

    @Test func aWorksheetPastTheBytesItMayTakeIsNotSaved() async throws {
        let digits = try ExpressionTree(
            root: Slot((1...ExpressionTree.maximumNodes).map { Node(id: NodeID($0), kind: .digit(Digit(1)!)) }))
        var worksheet = Worksheet()
        let count = SavedForm.maximumEncodedBytes / digits.encoded.count + 1
        worksheet.sections[0].lines = (0..<count).map { Line(id: LineID(2 + $0), expression: digits, origin: nil) }
        worksheet.nextIdentity = count + 2
        #expect(throws: SavedFormRefusal.self) { try worksheet.saved() }
    }

    @Test func aHostileFileNeverTraps() async throws {
        // A tree nested past JSON's own limit, and one nested past the tree's
        // depth bound in templates, are each refused on a phone's small stack.
        let line = SavedExample.bytes(#"{"version":1,"next":3,"sections":[{"id":1,"title":"","lines":[{"id":2,"tree":"#)
        let end = SavedExample.bytes("}]}]}")
        let brackets =
            SavedExample.bytes("{") + Array(repeating: UInt8(ascii: "["), count: 100_000)
            + Array(repeating: UInt8(ascii: "]"), count: 100_000) + SavedExample.bytes("}")
        let open = SavedExample.bytes(#"[{"id":1,"kind":"brackets","contents":"#)
        let templates =
            SavedExample.bytes(#"{"version":1,"root":"#) + Array(Array(repeating: open, count: 40_000).joined())
            + SavedExample.bytes("[]") + Array(Array(repeating: SavedExample.bytes("}]"), count: 40_000).joined())
            + SavedExample.bytes("}")
        #expect(templates.count < ExpressionTree.maximumEncodedBytes)
        for tree in [brackets, templates] {
            let file = line + tree + end
            #expect(SmallStack.run { SavedExample.refusal(file) == "tree" })
        }
        let saved = SavedExample.text(try await SavedExample.worksheet().saved())
        let answer = saved.replacing(
            #"{"asked":["sqrt",2]"#,
            with: #"{"asked":"# + String(repeating: "[", count: 50_000) + String(repeating: "]", count: 50_000))
        let read = try Worksheet(saved: SavedExample.bytes(answer))
        #expect(read.lines[1].state == .waiting(try WorksheetModelTests.simplify(#"["sqrt",2]"#)))
        // Every byte of the fixture changed to each of a few others is read or refused, never trapped on.
        let committed = try SavedExample.committed()
        for index in committed.indices {
            for byte in [UInt8(ascii: "0"), UInt8(ascii: "}"), UInt8(ascii: "\""), UInt8(ascii: "\\")]
            where committed[index] != byte {
                var changed = committed
                changed[index] = byte
                if let worksheet = try? Worksheet(saved: changed) {
                    #expect(try Worksheet(saved: try worksheet.saved()) == worksheet, "\(index)")
                }
            }
        }
    }

}
