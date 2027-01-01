import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// An answer in its cases in a saved worksheet: version 10 alone writes them, and only
/// where an earlier one would not say the answer or would say another.
struct SavedCasesTests {
    /// The answers that an earlier version says too, with the first that does. Each is of
    /// one case with one unknown, and the numbers in it are of one family.
    private static let before = [
        "a whole number but 0": 4, "an integral at all but one value of a letter": 8,
        "only for some values of two letters": 8, "not where a root is negative": 4,
        "not where it divides by 0, for some values of a letter": 8,
        "a case between two values of a letter": 8, "every number but 0, of an equation": 4,
    ]

    private static func answered(_ example: ReplyCases.Case, in held: Worksheet = Worksheet()) throws -> Worksheet {
        try (held.sections.isEmpty ? held.applying(.insertSection(title: "", index: 0)) : held).answered(example)
    }

    private static func version(of worksheet: Worksheet) throws -> Int? {
        SavedExample.text(try worksheet.saved()).wholeMatch(of: /\{"version":([0-9]+),.*/).flatMap { Int($0.1) }
    }

    /// The cases of an answer as its reply writes them, which a file has the same.
    private static func cases(in example: ReplyCases.Case) -> String {
        String(SavedExample.text(example.reply).dropFirst(#"{"version":6,"#.count).dropLast())
    }

    @Test func theVersionTenFixtureReadsAsTheWorksheetItSaves() async throws {
        let committed = try CommittedFile.bytes("fixtures/worksheet-version-10.json")
        let worksheet = try await SavedExample.worksheet(asIn: 10)
        let read = try Worksheet(saved: committed)
        #expect(await Settling.natively(read) == worksheet)
        #expect(try read.saved() == committed)
        #expect(try worksheet.saved() == committed)
        for example in ReplyCases.held { #expect(SavedExample.text(committed).contains(Self.cases(in: example))) }
    }

    /// Any answer there is comes back as it was, on its own and beside others, and its
    /// line asks nothing.
    @Test func everyAnswerIsReadBackAndAnEarlierVersionIsWrittenWhereItSaysTheSame() async throws {
        for example in ReplyCases.held {
            let worksheet = try Self.answered(example)
            let saved = try worksheet.saved()
            #expect(try Self.version(of: worksheet) == Self.before[example.name] ?? 10, "\(example.name)")
            #expect(
                SavedExample.text(saved).contains(Self.cases(in: example)) == (Self.before[example.name] == nil),
                "\(example.name)")
            let read = try Worksheet(saved: saved)
            #expect(read.lines.last?.state == worksheet.lines.last?.state, "\(example.name)")
            #expect(await Settling.natively(read) == worksheet.settled, "\(example.name)")
            // Without its answer it is what it was.
            let line = try #require(worksheet.lines.last)
            let without = try worksheet.applying(.removeLine(line.id))
            let question = without.lines.first?.expression
            let earlier = question?.holdsASystemOrAChain == true ? 9 : question?.holdsAComparison == true ? 6 : 4
            #expect(try Self.version(of: without) == earlier, "\(example.name)")
        }
    }

    /// Every earlier file, with an answer only version 10 says typed last, is version 10,
    /// with each other answer in it as cases, and reads as it did; and it is what it was
    /// once that line is gone.
    @Test func anEarlierFileIsWrittenInVersionTenOnlyWhileItHoldsSuchAnAnswer() async throws {
        let example = try #require(ReplyCases.held.first { Self.before[$0.name] == nil })
        let conditioned = try #require(ReplyCases.held.first { Self.before[$0.name] == 8 })
        for earlier in 4...9 {
            var worksheet = try Worksheet(
                saved: CommittedFile.bytes("fixtures/worksheet-version-\(min(earlier, 7)).json"))
            // The answer that says where it holds in the files of these is of letters its question has none of.
            if earlier >= 8 { worksheet = try Self.answered(conditioned, in: worksheet) }
            if earlier == 9 { worksheet = try await worksheet.typing(SavedExample.system) }
            worksheet = await Settling.natively(worksheet)
            #expect(try Self.version(of: worksheet) == earlier)
            let with = try Self.answered(example, in: worksheet)
            #expect(try Self.version(of: with) == 10, "\(earlier)")
            #expect(!SavedExample.text(try with.saved()).contains(#""only-where":"#), "\(earlier)")
            let read = await Settling.natively(try Worksheet(saved: try with.saved()))
            #expect(read == with, "\(earlier)")
            let added = read.lines.suffix(2).map(\.id)
            let without = try read.applying(.removeLine(added[1])).applying(.removeLine(added[0]))
            #expect(try Self.version(of: without) == earlier, "\(earlier)")
            #expect(without.lines == worksheet.lines, "\(earlier)")
        }
    }

    /// An answer that is none, or not to what its line asks, is let go whole: the file is
    /// opened, the line says or asks what it did before it was answered, and never shows
    /// half of it.
    @Test func whatIsNoAnswerIsLetGoAndItsLineIsAsOneWithNone() throws {
        var count = 0
        for refused in ReplyCases.refused {
            guard SavedExample.text(refused.reply).contains(#""cases":"#),
                let example = ReplyCases.held.first(where: {
                    $0.request == refused.request && Self.before[$0.name] == nil
                })
            else { continue }
            let saved = SavedExample.text(try Self.answered(example).saved())
            let planted = saved.replacing(Self.cases(in: example), with: Self.cases(in: refused))
            #expect(planted != saved, "\(refused.name)")
            count += 1
            let read = try Worksheet(saved: SavedExample.bytes(planted))
            guard let line = read.lines.last else { continue }
            if case .answered = line.state { Issue.record("\(refused.name) is taken") }
            #expect(line.state.forms.isEmpty && line.saved == nil, "\(refused.name)")
        }
        #expect(count > 40)
    }

    /// The cases of version 10 in a file that says it is an earlier one are let go, and an
    /// earlier answer's own keys in one of version 10; and a line that solves for more than
    /// one name is in no earlier file, so one that says so is damaged.
    @Test func aVersionHoldsNoAnswerOfAnother() throws {
        let cases = try #require(ReplyCases.held.first { $0.name == "no value where a is 0" })
        let pair = try #require(ReplyCases.held.first { $0.name == "a pair, or another" })
        let (one, several) = (
            SavedExample.text(try Self.answered(cases).saved()), SavedExample.text(try Self.answered(pair).saved())
        )
        #expect(one.hasPrefix(#"{"version":10,"#) && several.hasPrefix(#"{"version":10,"#))
        for earlier in 1...9 {
            let start = #"{"version":\#(earlier),"#
            let read = try Worksheet(saved: SavedExample.bytes(one.replacing(#"{"version":10,"#, with: start)))
            #expect(read.asking.count == 1, "\(earlier)")
            let held = SavedExample.bytes(several.replacing(#"{"version":10,"#, with: start))
            #expect(SavedExample.refusal(held) == "unreadable", "\(earlier)")
        }
        let whole = try #require(ReplyCases.held.first { Self.before[$0.name] == 8 })
        let eight = SavedExample.text(try Self.answered(whole).saved())
        #expect(try Worksheet(saved: SavedExample.bytes(eight)).asking.isEmpty)
        let ten = eight.replacing(#"{"version":8,"#, with: #"{"version":10,"#)
        #expect(try Worksheet(saved: SavedExample.bytes(ten)).asking.count == 1)
    }

    /// The rule for an answer saved before: one to an equation with another letter is not
    /// known to be all there is, nothing is asked again, and what is shown is the same.
    @Test func anAnswerSavedBeforeIsShownAsItWasAndNotTakenForTheWhole() throws {
        for (equation, isWhole) in [(#"["eq",["pow","x",2],4]"#, true), (#"["eq",["mul","a","x"],"b"]"#, false)] {
            let request = EngineRequest(
                operation: .solve, expression: try Typed.structure(equation), arguments: [try Typed.structure(#""x""#)])
            let form = EngineResult.Form(try Typed.structure(#"["eq","x",["add",2,"b"]]"#))
            let answers: [(EngineResult, String)] = [
                (EngineResult(form, check: .symbolic), "4"),
                (EngineResult(form, check: .symbolic, remark: [.realSolutionsOnly]), "4"),
                (EngineResult(form, check: .symbolic, remark: [.notWhereItDividesByZero]), "4"),
                (EngineResult(form, check: .symbolic, onlyWhere: try Typed.condition(#"[["gt","b",0]]"#)), "8"),
                // The remark says why, and the names where: neither is left out for the other.
                (
                    EngineResult(
                        form, check: .symbolic, remark: [.notWhereItDividesByZero],
                        onlyWhere: try Typed.condition(#"["a","b"]"#)), "8"
                ),
                (EngineResult(.noSolution), "4"), (EngineResult(.everyNumber), "4"),
            ]
            for (answer, version) in answers {
                let given = answer.saidBefore(of: request)
                let isKnownWhole = isWhole && answer.onlyWhere == nil
                #expect(given.isWhole == isKnownWhole, "\(equation) \(version)")
                let worksheet = try Worksheet().applying(.insertSection(title: "", index: 0))
                    .answered(request, with: given)
                let saved = SavedExample.text(try worksheet.saved())
                #expect(saved.hasPrefix(#"{"version":\#(version),"#), "\(equation) \(saved)")
                #expect(!saved.contains(#""others""#) && !saved.contains(#""cases""#))
                let read = try Worksheet(saved: SavedExample.bytes(saved))
                #expect(read.lines[1].state == worksheet.lines[1].state && read.asking.isEmpty, "\(equation)")
                let state = read.lines[1].state
                #expect(state.forms == LineState.answered(.result(answer), for: request).forms)
                #expect(state.remark == answer.remark && state.sentence == answer.sentence?.text)
                #expect(state.condition == answer.onlyWhere.map(ConditionForm.init))
            }
        }
    }
}
