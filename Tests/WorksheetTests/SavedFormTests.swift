import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A worksheet has one saved form, with a version: it is saved and read
/// back the same, with the engine's answers and how each was checked, and
/// every earlier version is read forever after. Reading works nothing out but
/// a line that is one plain number: what else the native arithmetic answers is
/// worked out afterwards, by the recalculation.
struct SavedFormTests {
    @Test func theVersionFiveFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try SavedExample.committed()
        let worksheet = try await SavedExample.worksheet()
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(read.lines.compactMap(\.plot) == [0])
        #expect(read.lines.map(\.range).compactMap(\.self) == [try SliderRange(from: "-2.5", to: "4")])
        #expect(read.lines.compactMap(\.point) == [try #require(worksheet.lines.last?.point)])
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
    }

    /// Version 4 had no point of the graph, version 3 no slider's range, and version 2 no plotted line. Each
    /// is saved again in the version this app writes, and neither may hold
    /// what a later one added.
    @Test func theVersionFourToTwoFixturesReadAsTheSameWorksheetWithoutWhatCameLater() async throws {
        for (version, bytes) in [
            (4, try SavedExample.versionFour()), (3, try SavedExample.versionThree()),
            (2, try SavedExample.versionTwo()),
        ] {
            let read = try Worksheet(saved: bytes)
            #expect(await Settling.natively(read) == (try await SavedExample.worksheet(asIn: version)))
            #expect(SavedExample.text(try read.saved()) == (try Self.committed(asIn: version)))
            let later = try Self.committed(asIn: version + 1)
            let planted = #"{"version":\#(version)"# + later.dropFirst(#"{"version":5"#.count)
            #expect(SavedExample.refusal(SavedExample.bytes(planted)) == "unreadable")
        }
    }

    /// A worksheet with no point is written in version 4, byte for byte as
    /// an app that knows no later version writes it, and is again once its
    /// point is removed or emptied.
    @Test func onlyAWorksheetThatHoldsAPointIsWrittenInVersionFive() async throws {
        let four = try SavedExample.versionFour()
        #expect(try Worksheet(saved: four).saved() == four)
        let holding = try await SavedExample.worksheet()
        #expect(SavedExample.text(try holding.saved()).hasPrefix(#"{"version":5,"#))
        let point = try #require(holding.lines.last)
        for change in [Change.removeLine(point.id), .editLine(point.id, .empty)] {
            #expect(SavedExample.text(try holding.applying(change).saved()).hasPrefix(#"{"version":4,"#))
        }
    }

    @Test func theVersionSixFixtureReadsAsTheWorksheetWithAnInequalityItSaves() async throws {
        let committed = try SavedExample.versionSix()
        let worksheet = try await SavedExample.worksheet(asIn: 6)
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(read.lines.last?.state == .asTyped)
    }

    /// An app that reads no version 6 says a newer version saved the
    /// worksheet, and not that the file is damaged. So one that holds an
    /// inequality's sign, in a line that reads or not, is written as that,
    /// and one that no longer does as it was before; and a file that says it
    /// is an earlier version and holds one is damaged.
    @Test func onlyAWorksheetThatHoldsAnInequalityIsWrittenInVersionSix() async throws {
        for (earlier, bytes) in [(5, try SavedExample.committed()), (4, try SavedExample.versionFour())] {
            let worksheet = try Worksheet(saved: bytes)
            let typed = try await worksheet.typing(#"["lt","y",1]"#)
            let saved = SavedExample.text(try typed.saved())
            #expect(saved.hasPrefix(#"{"version":6,"#))
            let line = try #require(typed.lines.last)
            // The sign counts wherever its line is.
            let below = SavedExample.text(try await typed.typing("7").saved())
            #expect(below.hasPrefix(#"{"version":6,"#))
            #expect(
                SavedExample.text(try typed.applying(.editLine(line.id, .empty)).saved())
                    .hasPrefix(#"{"version":\#(earlier),"#))
            let planted = #"{"version":\#(earlier),"# + saved.dropFirst(#"{"version":6,"#.count)
            #expect(SavedExample.refusal(SavedExample.bytes(planted)) == "unreadable")
        }
        let sign = Node(id: NodeID(1), kind: .comparison(.greater))
        for unread in [Node(id: NodeID(2), kind: .brackets(Slot([sign]))), sign] {
            let tree = try ExpressionTree(root: Slot([unread]))
            let worksheet = Worksheet()
            let typed = try worksheet.applying(
                .insertLine(tree, origin: nil, section: worksheet.sections[0].id, index: 0))
            #expect(SavedExample.text(try typed.saved()).hasPrefix(#"{"version":6,"#))
        }
    }

    /// The committed file, or as it is written without what came after
    /// `version`.
    private static func committed(asIn version: Int) throws -> String {
        var text = SavedExample.text(try SavedExample.committed())
        if version < 5, let line = text.range(of: #",{"id":14,"#) {
            text =
                text[..<line.lowerBound].replacing(#"{"version":5,"next":15"#, with: #"{"version":4,"next":14"#)
                + "]}]}"
        }
        if version < 4 { text = text.replacing(#","range":"-2.5:4""#, with: "") }
        if version < 3 { text = text.replacing(#","plot":0"#, with: "") }
        return text
    }

    /// Version 1 said only whether an answer was checked, and every check
    /// was then symbolic, so it reads as that, and is saved again in the
    /// version this app writes.
    @Test func theVersionOneFixtureReadsAsTheSameWorksheetCheckedSymbolically() async throws {
        let worksheet = try await SavedExample.worksheet(asIn: 1)
        let read = try Worksheet(saved: try SavedExample.versionOne())
        #expect(await Settling.natively(read) == worksheet)
        #expect(SavedExample.text(try read.saved()) == (try Self.committed(asIn: 1)))
        #expect(SavedExample.text(try SavedExample.versionOne()).contains(#""checked":true"#))
        #expect(read.lines[8].state == worksheet.lines[8].state)
        guard case .answered(.result(let result), _) = read.lines[8].state else {
            Issue.record("the solve line has no result")
            return
        }
        #expect(result.check == .symbolic)
    }

    @Test func anAnswerCheckedNumericallyIsSavedAndReadBackSo() async throws {
        let saved = SavedExample.text(try await SavedExample.worksheet().saved())
        let numerically = saved.replacing(#""checked":"symbolically""#, with: #""checked":"numerically""#)
        #expect(numerically != saved)
        let read = try Worksheet(saved: SavedExample.bytes(numerically))
        guard case .answered(.result(let result), _) = read.lines[8].state else {
            Issue.record("the solve line has no result")
            return
        }
        #expect(result.check == .numeric)
        #expect(SavedExample.text(try read.saved()) == numerically)
    }

    @Test func aWorksheetIsReadBackWithTheEnginesAnswersAndWorksOutTheRestAgain() async throws {
        let worksheet = try await SavedExample.worksheet()
        let read = try Worksheet(saved: try worksheet.saved())
        let half = try WorksheetModelTests.simplify(#"["div",1,2]"#)
        let waiting = try WorksheetModelTests.simplify(#"["add","y",1]"#)
        #expect(read.asking.map(\.request) == [half, waiting])
        #expect(read.lines[2].state == .waitingForInput(try VariableTests.name("x")))
        let worked = await Settling.natively(read)
        #expect(worked == worksheet)
        #expect(worked.asking.map(\.request) == [waiting])
        #expect(worked.lines[0].state == (try VariableTests.number(#"["div",1,2]"#)))
        #expect(read.lines[3].state.sentence == "This is not defined.")
        #expect(read.lines[1].state == worksheet.lines[1].state)
        #expect(read.sections[0].title == #"Kräfte "net" \ N"#)
        #expect(read.nextIdentity == worksheet.nextIdentity)
    }

    @Test func anAnswerIsTakenBackOnlyForTheSameQuestionAndOnlyFromTheEngine() async throws {
        let saved = SavedExample.text(try await SavedExample.worksheet().saved())
        let asked = #"{"asked":["sqrt",2],"forms":"#
        #expect(saved.contains(asked))
        let changed = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(asked, with: #"{"asked":["sqrt",3],"forms":"#)))
        #expect(changed.lines[1].state == .waiting(try WorksheetModelTests.simplify(#"["sqrt",2]"#)))
        #expect(changed.lines[2].state == .waitingForInput(try VariableTests.name("a")))
        let unknown = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(#""failed":"not-defined""#, with: #""failed":"planted""#)))
        #expect(unknown.lines[3].state == .waiting(try WorksheetModelTests.simplify(#"["ln",0]"#)))
        let malformed = try Worksheet(
            saved: SavedExample.bytes(saved.replacing(#""checked":"symbolically""#, with: #""checked":true"#)))
        #expect(malformed.lines[8].state == .waiting(try Self.solve()))
        // A line the native arithmetic answers is worked out again, whatever is kept for it.
        let one = try await Worksheet().typing(#"["add",1,1]"#)
        let planted = SavedExample.text(try one.saved()).replacing(
            #"]}}]}]}"#,
            with:
                #"]},"answer":{"asked":["add",1,1],"forms":[{"expression":3,"approximate":false}],"checked":"no"}}]}]}"#
        )
        #expect(planted.contains("answer"))
        let read = try Worksheet(saved: SavedExample.bytes(planted))
        #expect(read.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add",1,1]"#)))
        #expect(await Settling.natively(read).lines[0].state == (try VariableTests.number(#"["add",1,1]"#)))
    }

    @Test func aSentenceAboutTheEngineRatherThanTheQuestionIsNotKept() async throws {
        let typed = try await Worksheet().typing(#"["sqrt",2]"#, #"["sqrt",3]"#, #"["sqrt",5]"#)
        var worksheet = typed
        for (line, sentence) in zip(typed.lines, [Sentence.engineDidNotLoad, .couldNotDoThis, .noSolution]) {
            let request = try WorksheetModelTests.simplify(
                SavedExample.text(try line.expression.read().encodedExpression()))
            worksheet = worksheet.answering(line.id, request, with: .failed(sentence))
        }
        #expect(
            worksheet.lines.map(\.state.sentence) == [
                Sentence.engineDidNotLoad.text, Sentence.couldNotDoThis.text, Sentence.noSolution.text,
            ])
        let saved = SavedExample.text(try worksheet.saved())
        #expect(
            !saved.contains("engine-did-not-load") && !saved.contains("could-not-do-this")
                && saved.contains("no-solution"))
        let read = try Worksheet(saved: SavedExample.bytes(saved))
        #expect(read.asking.map(\.line) == [typed.lines[0].id, typed.lines[1].id])
        #expect(read.lines[2].state == worksheet.lines[2].state)
        let planted = saved.replacing(#""failed":"no-solution""#, with: #""failed":"engine-did-not-load""#)
        #expect(try Worksheet(saved: SavedExample.bytes(planted)).asking.count == 3)
    }

    @Test func readingWorksNothingOutSoALongLineOfFractionsIsReadAtOnce() async throws {
        // 1/2 + 1/3 + … + 1/1201, which the native arithmetic takes seconds
        // over in a debug build. Reading is held to the cost of working one of
        // them out, both in the processor's time, whatever else the machine does.
        let sum = Structure.operation(
            .add,
            (2...1_201).map {
                .operation(.div, [.whole(WholeNumber(digits: "1")!), .whole(WholeNumber(digits: "\($0)")!)])
            })
        let tree = try ExpressionTree(writing: sum, ids: IdentitySource())
        var worksheet = Worksheet()
        worksheet.sections[0].lines = (2...4).map { Line(id: LineID($0), expression: tree, origin: nil) }
        worksheet.nextIdentity = 5
        let saved = try worksheet.saved()
        var read: Worksheet?
        let reading = ProcessorTime.ofThread { read = try? Worksheet(saved: saved) }
        let working = try ProcessorTime.ofThread { _ = try sum.exactValue() }
        // Working one of the three out would take the reading past this.
        #expect(reading * 4 < working)
        #expect(
            read?.lines.map(\.state)
                == Array(
                    repeating: .waiting(EngineRequest(operation: .simplify, expression: sum, arguments: [])), count: 3))
    }

    private static func solve() throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try Typed.structure(#"["eq",["add",["mul",2,"y"],3],7]"#),
            arguments: [try Typed.structure(#""y""#)])
    }

}
