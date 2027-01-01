import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// Which cases of an answer are shown at first, in what order its solutions are, and
/// with which letters its numbers are written.
struct CasesFormTests {
    private static let system = "a line of solutions where k is 2, and none elsewhere"

    /// The answer in the cases `cases` holds, to what an example asks.
    private static func state(_ cases: [String], isWhole: Bool = true, to name: String = system) throws -> LineState {
        let example = try #require(ReplyCases.held.first { $0.name == name })
        let body = #""cases":[\#(cases.joined(separator: ","))]"# + (isWhole ? "" : #","others":"not-given""#)
        let request = try EngineRequest(encoded: example.request)
        let reply = try EngineReply(
            encoded: Array(#"{"version":\#(EngineCoding.version),\#(body)}"#.utf8), to: request)
        guard case .result(let result) = reply else {
            Issue.record("\(body) is no result")
            return .empty
        }
        return .answered(.result(result), for: request)
    }

    private static func cases(_ state: LineState, avoiding used: Set<Name> = []) throws -> CasesForm {
        guard case .cases(let cases) = state.forms(wholeNumber: nil, avoiding: used).first?.content else {
            throw NoCases()
        }
        return cases
    }

    private struct NoCases: Error {}

    private static func sentence(_ statements: String) -> String {
        #"{"where":[\#(statements)],"failed":"no-solution"}"#
    }

    private static func gives(_ expression: String) -> String {
        #"{"checked":"symbolically","forms":[{"expression":\#(expression),"approximate":false}]}"#
    }

    /// The usual case is the one that asks for no letter to be one number. The others are
    /// behind the button, but where none is usual, or two are, all are shown.
    @Test func theUsualCaseIsShownAndTheOthersCanBe() throws {
        let (not, less) = (Self.sentence(#"["ne","k",2]"#), Self.sentence(#"["lt","k",2]"#))
        let (two, three) = (Self.sentence(#"["eq","k",2]"#), Self.sentence(#"["eq","k",3]"#))
        let some = Self.sentence(#"["some","k"]"#)
        func counts(_ cases: String..., isWhole: Bool = true) throws -> [Int] {
            let form = try Self.cases(try Self.state(cases, isWhole: isWhole))
            #expect(form.leavesSomeOut == !isWhole)
            return [form.shown.count, form.others.count]
        }
        #expect(try counts(not, two) == [1, 1] && counts(two, not) == [1, 1])
        #expect(try counts(two, less, three, isWhole: false) == [1, 2])
        #expect(try counts(two, three, isWhole: false) == [2, 0])
        #expect(try counts(not, less, two, isWhole: false) == [3, 0])
        #expect(try counts(not, isWhole: false) == [1, 0])
        // One that says it is only for some values of a letter is not the usual one.
        #expect(try counts(some, two, isWhole: false) == [2, 0])
        let usual = try Self.cases(try Self.state([two, not]))
        #expect(usual.shown[0].condition?.spokenForm == "Only where k is not equal to 2.")
    }

    /// Those with i in them are after the others, in both forms alike.
    @Test func realSolutionsAreBeforeTheRest() throws {
        let unit = #"["constant","i"]"#
        let pairs = [(unit, "1"), ("2", unit), ("3", "4")].map { #"["system",["eq","x",\#($0)],["eq","y",\#($1)]]"# }
        let state = try Self.state([Self.gives(#"["list",\#(pairs.joined(separator: ","))]"#)])
        guard case .solutions(let solutions) = try Self.cases(state).shown[0].content else { throw NoCases() }
        let first = solutions.map { solution -> String in
            if case .maths(let tree) = solution.parts[0].pieces[0] { tree.spokenForm() } else { "" }
        }
        #expect(first == ["x equals 3", "x equals the imaginary unit i", "x equals 2"])
    }

    /// The letters pass over each name on any line, above and below, and what an operation
    /// took; and an answer with more numbers than there are letters says it cannot be written.
    @Test func theLettersForItsNumbersAreInUseNowhere() async throws {
        let example = try #require(ReplyCases.held.first { $0.name == Self.system })
        func said(_ typed: String) async throws -> [String] {
            let worksheet = try await Worksheet().typing(typed).answered(example)
            let line = try #require(worksheet.lines.last)
            let used = worksheet.namesToAvoid(for: line)
            guard case .cases(let cases) = ShownForms().form(of: line, avoiding: used)?.content else { return [] }
            return cases.others[0].numbers
        }
        let (none, one, three) = (
            try await said("7"), try await said(#"["define","t",3]"#), try await said(#"["add","t","s","r"]"#)
        )
        #expect(none == ["Here t is any number."] && one == ["Here s is any number."])
        #expect(three == ["Here u is any number."])
        let state = LineState.answered(
            .result(try Self.result(example)), for: try EngineRequest(encoded: example.request))
        let all = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".compactMap { Name(String($0)) })
        #expect(state.forms(wholeNumber: nil, avoiding: all).isEmpty)
        #expect(state.forms(wholeNumber: nil, avoiding: all.subtracting([Name("Q")!])).count == 1)
    }

    private static func result(_ example: ReplyCases.Case) throws -> EngineResult {
        let request = try EngineRequest(encoded: example.request)
        guard case .result(let result) = try EngineReply(encoded: example.reply, to: request) else { throw NoCases() }
        return result
    }

    @Test func freeAndWholeNumbersHaveLettersOfTheirOwn() throws {
        let used: Set<Name> = [Name("t")!, Name("m")!]
        let letters = try #require(Name.forNumbers(free: 3, whole: 3, avoiding: used))
        #expect(letters.free.map(\.text) == ["s", "r", "u"] && letters.whole.map(\.text) == ["k", "n", "j"])
        let many = try #require(Name.forNumbers(free: 20, whole: 20, avoiding: []))
        #expect(Set(many.free + many.whole).count == 40)
        #expect(Name.forNumbers(free: 30, whole: 30, avoiding: []) == nil)
        #expect(!many.free.contains(Name("e")!) && !many.free.contains(Name("i")!))
    }

    /// The other cases stay open while the line holds what it did, as when an answer to it
    /// comes again, and are no part of what is saved.
    @Test func theOtherCasesAreOpenUntilTheyAreClosedOrTheLineChanges() async throws {
        let worksheet = try await Worksheet().typing("7", "8")
        var shown = ShownForms()
        let (first, second) = (worksheet.lines[0], worksheet.lines[1])
        shown.toggleOtherCases(of: first)
        #expect(shown.showsOtherCases(of: first) && !shown.showsOtherCases(of: second))
        let typed = try worksheet.applying(.editLine(first.id, second.expression))
        #expect(!shown.showsOtherCases(of: try #require(typed.line(first.id))))
        shown.toggleOtherCases(of: first)
        #expect(!shown.showsOtherCases(of: first))
    }
}
