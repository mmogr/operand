import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// Following a worksheet while work is under way: two follows at once, a
/// long native working out cancelled, and undo and a drag while the engine
/// works.
@Suite(.timeLimit(.minutes(1)))
struct RecalculationRaceTests {
    private static let two = #"["define","a",["sqrt",2]]"#
    private static let three = #"["define","a",["sqrt",3]]"#

    /// Two follows from different tasks end in either order. Whichever ends
    /// last is what the line was last started on, so the holder follows its
    /// latest worksheet once both have ended. Each order is run, rather than
    /// left to the scheduler: with the older ended last, its request is the
    /// one the engine holds until that last follow cancels it.
    @Test(arguments: [false, true])
    func overlappingFollowsLeaveNoStaleRequestAndTheLatestIsAnswered(olderEndsLast: Bool) async throws {
        let (asked2, asked3) = (try RecalculationTests.ask(#"["sqrt",2]"#), try RecalculationTests.ask(#"["sqrt",3]"#))
        let engine = ScriptedEngine(script: [
            asked2: .held(.result(try RecalculationTests.result(#"["sqrt",2]"#))),
            asked3: .result(try RecalculationTests.result(#"["sqrt",3]"#)),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.two)
        let edited = try typed.applying(.editLine(typed.lines[0].id, try Typed.tree(Self.three)))
        let (first, second) = olderEndsLast ? (edited, typed) : (typed, edited)
        var pending = await recalculation.follow(first)
        pending += await recalculation.follow(second)
        var worksheet = edited
        pending += await recalculation.follow(worksheet)
        while !pending.isEmpty {
            let next = pending.removeFirst()
            if let answer = await recalculation.answer(to: next) {
                worksheet = worksheet.answering(next.line, next.request, with: answer)
            }
            pending += await recalculation.follow(worksheet)
        }
        #expect(
            worksheet.lines[0].state == .answered(.result(try RecalculationTests.result(#"["sqrt",3]"#)), for: asked3))
        #expect(worksheet.asking.isEmpty)
        // The stale request never ran to its end: it was superseded, or
        // cancelled before or after the engine began it.
        #expect(!(await engine.events).contains(.ended(asked2)))
    }

    @Test func aLongNativeWorkingOutIsStoppedOnceItsLineChanges() async throws {
        let sum = Structure.operation(
            .add,
            (2...1_201).map {
                .operation(.div, [.whole(WholeNumber(digits: "1")!), .whole(WholeNumber(digits: "\($0)")!)])
            })
        let worksheet = try Worksheet().applying(
            .insertLine(
                try ExpressionTree(writing: sum, ids: IdentitySource()), origin: nil, section: SectionID(1), index: 0))
        let recalculation = Recalculation(EngineQueue(ScriptedEngine()))
        let started = await recalculation.follow(worksheet)
        #expect(started.map(\.request.isNative) == [true])
        let edited = try worksheet.applying(.editLine(worksheet.lines[0].id, try Typed.tree(#"["add",1,1]"#)))
        let again = await recalculation.follow(edited)
        // Worked out to the end, the sum would be answered with its number
        // however late the cancel came; it has no answer only if it was
        // stopped, which `exactValue(stoppingWhen:)` does by refusing it.
        #expect(await recalculation.answer(to: started[0]) == nil)
        #expect(throws: ArithmeticRefusal.stopped) { try sum.exactValue(stoppingWhen: { true }) }
        #expect(await recalculation.answer(to: again[0]) == .number(try Typed.number("2")))
    }

    @Test func undoWhileTheEngineWorksCancelsWhatTheLineAskedAndGivesBackItsAnswer() async throws {
        let (asked2, asked3) = (try RecalculationTests.ask(#"["sqrt",2]"#), try RecalculationTests.ask(#"["sqrt",3]"#))
        let engine = ScriptedEngine(script: [
            asked2: .result(try RecalculationTests.result(#"["sqrt",2]"#)),
            asked3: .held(.result(try RecalculationTests.result(#"["sqrt",3]"#))),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        let settled = await Settling.settle(History(try await Worksheet().typing(Self.two)), recalculation)
        let changed = try settled.applying(.editLine(settled.present.lines[0].id, try Typed.tree(Self.three)))
        let started = await recalculation.follow(changed.present)
        await engine.wait(for: .began(asked3))
        let undone = try #require(changed.undone())
        #expect(await recalculation.follow(undone.present).isEmpty)
        #expect(await recalculation.answer(to: started[0]) == nil)
        await engine.wait(for: .stopped(asked3))
        #expect(undone.present.lines[0].state == settled.present.lines[0].state)
        #expect(undone.present.asking.isEmpty)
    }

    @Test func aDragWithTheEnginesAnswersInBetweenIsStillOneStep() async throws {
        var script: [EngineRequest: ScriptedEngine.Reply] = [:]
        for value in 2...6 {
            script[try RecalculationTests.ask(#"["sqrt",\#(value)]"#)] = .result(
                try RecalculationTests.result(#"["sqrt",\#(value)]"#))
        }
        let recalculation = Recalculation(EngineQueue(ScriptedEngine(script: script)))
        let start = await Settling.settle(History(try await Worksheet().typing(Self.two)), recalculation)
        var history = start
        for value in 3...6 {
            let tree = try Typed.tree(#"["define","a",["sqrt",\#(value)]]"#)
            history = try history.applying(.editLine(start.present.lines[0].id, tree), gesture: Gesture(7))
            history = await Settling.settle(history, recalculation)
        }
        #expect(history.present.lines[0].state.sentence == nil)
        let undone = try #require(history.undone())
        #expect(!undone.canUndo)
        #expect(undone.present.sections == start.present.sections)
    }
}
