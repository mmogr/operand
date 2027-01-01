import EngineInterface
import Testing

@testable import Worksheet

/// What a waiting line shows: nothing until it has waited the delay for one
/// request, then that it is working, or that the engine is loading when it needs
/// the engine; and nothing once it no longer waits for what it was noted for.
struct LineProgressTests {
    private static let root = #"["sqrt",2]"#

    @Test func theDelayIsThreeHundredMilliseconds() {
        #expect(LineProgress.delay == .milliseconds(300))
        #expect(LineProgress.working.sentence == "Being worked out.")
        #expect(LineProgress.loading.sentence == "Getting ready to work this out.")
    }

    @Test func aLineShowsItIsWorkingOnlyOnceTheDelayHasPassedForWhatItWaitsFor() async throws {
        let asked = try RecalculationTests.ask(Self.root)
        let typed = try await Worksheet().typing(Self.root)
        var overdue = Overdue()
        #expect(overdue.progress(of: typed.lines[0], engine: .ready) == nil)
        overdue.passed(typed.lines[0].id, try RecalculationTests.ask(#"["sqrt",3]"#), in: typed)
        #expect(overdue.progress(of: typed.lines[0], engine: .ready) == nil)
        overdue.passed(typed.lines[0].id, asked, in: typed)
        #expect(overdue.progress(of: typed.lines[0], engine: .ready) == .working)
        #expect(overdue.progress(of: typed.lines[0], engine: .failed(.engineBusy)) == .working)
    }

    @Test func aLineAnsweredOrChangedIsLetGoAndShowsNothing() async throws {
        let asked = try RecalculationTests.ask(Self.root)
        let typed = try await Worksheet().typing(Self.root)
        let id = typed.lines[0].id
        var overdue = Overdue()
        overdue.passed(id, asked, in: typed)
        let answered = typed.answering(id, asked, with: .result(try RecalculationTests.result(Self.root)))
        #expect(overdue.progress(of: answered.lines[0], engine: .ready) == nil)
        let edited = try typed.applying(.editLine(id, try Typed.tree(#"["sqrt",3]"#)))
        overdue.follow(edited)
        let back = try edited.applying(.editLine(id, try Typed.tree(Self.root)))
        #expect(overdue.progress(of: back.lines[0], engine: .ready) == nil)
        let stopped = typed.stopping(id, asked)
        #expect(overdue.progress(of: stopped.lines[0], engine: .loading) == nil)
    }

    @Test func aLineThatNeedsTheEngineSaysItIsLoadingAndOneOfNativeShapeDoesNot() throws {
        var unworked = Worksheet()
        for expression in [Self.root, #"["div",1,3]"#] {
            let section = unworked.sections[0]
            unworked = try unworked.applying(
                .insertLine(try Typed.tree(expression), origin: nil, section: section.id, index: section.lines.count))
        }
        #expect(unworked.asking.count == 2)
        var overdue = Overdue()
        #expect(unworked.lines.map { overdue.progress(of: $0, engine: .loading) } == [nil, nil])
        for (line, request) in unworked.asking { overdue.passed(line, request, in: unworked) }
        #expect(unworked.lines.map { overdue.progress(of: $0, engine: .loading) } == [.loading, .working])
        #expect(unworked.lines.map { overdue.progress(of: $0, engine: .ready) } == [.working, .working])
    }
}
