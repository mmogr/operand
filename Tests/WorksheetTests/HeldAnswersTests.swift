import ExpressionCore
import Testing

@testable import Worksheet

/// What the lines go on showing while a slider moves.
@Suite(.timeLimit(.minutes(1)))
struct HeldAnswersTests {
    /// `a := 2` with its slider, a·x plotted, which waits for the engine,
    /// `a + 1`, and `7 + 1`, which does not use a.
    private static func worksheet() async throws -> Worksheet {
        try await SliderTests.plotted(["a:2", "a*x", "a+1", "7+1"], [1])
    }

    private static func moved(_ worksheet: Worksheet, to text: String) throws -> Worksheet {
        try worksheet.applying(.slide(worksheet.lines[0].id, try SliderTests.number(text)))
    }

    /// The answer the line at `index` of `worksheet` shows, dimmed or not.
    private static func answer(_ held: HeldAnswers, _ worksheet: Worksheet, _ index: Int) -> (LineState, isHeld: Bool) {
        let shown = held.shown(worksheet.lines[index])
        return (shown?.line.state ?? worksheet.lines[index].state, shown != nil)
    }

    @Test func aLineASliderMovesKeepsItsAnswerUntilTheNextOne() async throws {
        let before = try await Self.worksheet()
        var held = HeldAnswers()
        held.begin(moving: before.lines[0].id, in: before) { _ in nil }
        var now = before
        for text in ["2.2", "2.4", "2", "3"] {
            now = try Self.moved(now, to: text)
            held.follow(now)
            #expect(Self.answer(held, now, 2) == (before.lines[2].state, true), "\(text)")
            #expect(Self.answer(held, now, 3) == (before.lines[3].state, false), "\(text)")
            // The slider's own line has its number for its answer.
            let own = try #require(held.shown(now.lines[0]))
            #expect(own.isMoving && own.line == before.lines[0], "\(text)")
        }
        held.rest()
        #expect(held.shown(now.lines[0]) == nil)
        #expect(Self.answer(held, now, 2) == (before.lines[2].state, true))
        let settled = await now.settled
        #expect(settled.lines[2].state.isAnswered(try Typed.number("4")))
        #expect(settled.lines[2...].allSatisfy { held.shown($0) == nil })
    }

    /// A line worked out as the slider moves, as one a curve is drawn from
    /// is, comes back to its first answer at the first value, and must not
    /// show as it is there alone.
    @Test func anAnswerTheSliderComesBackToIsStillHeld() async throws {
        let before = try await Self.worksheet()
        var held = HeldAnswers()
        held.begin(moving: before.lines[0].id, in: before) { _ in nil }
        held.follow(try await Self.moved(before, to: "3").settled)
        #expect(Self.answer(held, before, 2) == (before.lines[2].state, true))
        held.rest()
        #expect(before.lines[2...].allSatisfy { held.shown($0) == nil })
    }

    @Test func aSliderThatMovesOnHoldsTheAnswersOfItsLastRestOrTheOnesBeforeWhereNoneCame() async throws {
        let before = try await Self.worksheet()
        var held = HeldAnswers()
        func move(_ worksheet: Worksheet, to text: String) throws -> Worksheet {
            held.begin(moving: worksheet.lines[0].id, in: worksheet) { _ in nil }
            let moved = try Self.moved(worksheet, to: text)
            held.follow(moved)
            return moved
        }
        let waiting = try move(before, to: "3")
        held.rest()
        let still = try move(waiting, to: "4")
        #expect(Self.answer(held, still, 2) == (before.lines[2].state, true))
        held.rest()
        let rested = await still.settled
        let last = try move(rested, to: "5")
        #expect(Self.answer(held, last, 2) == (rested.lines[2].state, true))
        #expect(rested.lines[2].state.isAnswered(try Typed.number("5")))
    }

    @Test func whyALineHasNoCurveIsHeldWithIt() async throws {
        let before = try await Self.worksheet()
        var held = HeldAnswers()
        held.begin(moving: before.lines[0].id, in: before) { $0.plot == nil ? nil : "It has none." }
        let now = try Self.moved(before, to: "3")
        held.follow(now)
        #expect(now.lines.map { held.shown($0)?.plotSentence } == [nil, "It has none.", nil, nil])
    }

    /// The number a slider moves is as wide at each value of a drag but for
    /// its sign and what is before the point.
    @Test func aMovingNumberHasTheDigitsAfterThePointTheStepHas() async throws {
        func shown(_ range: (String, String), at text: String) async throws -> Structure? {
            var worksheet = try await Self.worksheet()
            let id = worksheet.lines[0].id
            worksheet = try worksheet.applying(.setRange(id, try SliderRange(from: range.0, to: range.1)))
            worksheet = try worksheet.applying(.slide(id, try SliderTests.number(text)))
            guard case .operation(.define, let parts)? = try worksheet.sliders.first?.moving?.read() else { return nil }
            return parts[1]
        }
        for (range, text, unscaled, scale) in [
            (("-10", "10"), "2", "20", 1), (("-10", "10"), "-7.4", "-74", 1), (("-10", "10"), "0", "0", 1),
            (("-10", "10"), "10", "100", 1), (("0", "1"), "0.5", "50", 2), (("0", "3.14159"), "3.14159", "314159", 5),
        ] {
            let digits = try #require(
                WholeNumber(digits: unscaled.filter { $0 != "-" }, isNegative: unscaled.hasPrefix("-")))
            #expect(try await shown(range, at: text) == .decimal(digits, scale: scale), "\(text) of \(range)")
        }
        #expect(try await shown(("0", "1000"), at: "20") == .whole(try #require(WholeNumber(digits: "20"))))
    }
}
