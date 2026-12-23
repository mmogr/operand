import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A slider is found from the definition of a name a curve uses, and moving
/// it types that definition again.
@Suite(.timeLimit(.minutes(1)))
struct SliderTests {
    static func number(_ text: String) throws -> PlainNumber { try #require(PlainNumber(text: text)) }

    /// The lines typed, each of `plotted` then plotted.
    static func plotted(_ keys: [String], _ plotted: [Int]) async throws -> Worksheet {
        var worksheet = Worksheet()
        for line in keys { worksheet = try await worksheet.keying(line) }
        let ids = plotted.map { worksheet.lines[$0].id }
        for id in ids { worksheet = try await worksheet.changing(.plotLine(id)) }
        return worksheet
    }

    @Test func eachNameACurveUsesThatIsAPlainNumberHasOneSlider() async throws {
        for (keys, plotted, sliders) in [
            (["a:2", "a*x"], [1], ["a 2"]), (["a:-3", "a*x"], [1], ["a -3"]),
            // Typed as anything else it has none, and what it uses may.
            (["b:3", "a:-b", "a*x"], [2], ["b 3"]), (["a:1/2", "a*x"], [1], []),
            // Two curves use a, and none uses c.
            (["a:2", "c:4", "a*x", "x+a"], [2, 3], ["a 2"]), (["a:2", "f(x):ax", "f(x)"], [2], ["a 2"]),
            (["a:2", "a*x"], [], []), (["a:2", "f(a):a^2", "f(x)"], [2], []),
        ] {
            let worksheet = try await Self.plotted(keys, plotted)
            #expect(worksheet.sliders.map { "\($0.name.text) \($0.value.text)" } == sliders, "\(keys)")
            #expect(worksheet.sliders.allSatisfy { $0.range == .starting })
        }
    }

    @Test func movingItGivesEveryLineBelowTheExactValueAndTheCurveAtOnce() async throws {
        let worksheet = try await Self.plotted(["a:2", "a*x", "x^a", "a+1"], [1, 2])
        let slider = try #require(worksheet.sliders.first)
        for (text, exact) in [("0.2", #"["div",1,5]"#), ("-0.3", #"["div",-3,10]"#), ("0", "0"), ("7", "7")] {
            let moved = try worksheet.applying(.slide(slider.id, try Self.number(text)))
            #expect(moved.lines[0].state.isAnswered(try Typed.number(exact)), "\(text)")
            #expect(moved.sliders.map(\.value.text) == [text])
            // A fifth, and not the double nearest it, which has no odd root.
            #expect(moved.lines[2].curve == (try PlottedLineTests.height(#"["pow","x",\#(exact)]"#)), "\(text)")
            #expect(moved.lines[1].curve == (try PlottedLineTests.height(#"["mul",\#(exact),"x"]"#)), "\(text)")
            // The line below asks about the new value, and shows no answer.
            guard case .waiting(let request) = moved.lines[3].state else {
                Issue.record("a + 1 kept an answer")
                continue
            }
            #expect(request.expression == (try Typed.structure(#"["add",\#(exact),1]"#)))
        }
    }

    @Test func aDragIsOneStepAndOneThatEndsWhereItBeganIsNone() async throws {
        let worksheet = try await Self.plotted(["a:2", "a*x", "a+1"], [1])
        let id = worksheet.lines[0].id
        var history = History(worksheet)
        for tenths in 1...40 {
            history = try history.applying(
                .slide(id, try Self.number("\(tenths / 10).\(tenths % 10)")), gesture: Gesture(1))
        }
        #expect(history.depth == 1 && history.present.sliders.map(\.value.text) == ["4"])
        #expect(history.undone()?.present.sections == worksheet.sections)
        let back = try history.applying(.slide(id, try Self.number("2")), gesture: Gesture(1))
        #expect(back.depth == 0 && back.present.sections == worksheet.sections)
        let still = try History(worksheet).applying(.slide(id, try Self.number("2.0")), gesture: Gesture(1))
        #expect(still == History(worksheet))
        // After an undo in the middle of it, more of it is a step of its own.
        let more = try #require(history.undone()).applying(.slide(id, try Self.number("3")), gesture: Gesture(1))
        #expect(more.undone()?.present.sections == worksheet.sections)
    }

    @Test func aValueTypedOutsideTheRangeWidensItAndIsKeptOnlyOnceMoved() async throws {
        let worksheet = try await Self.plotted(["a:2", "a*x"], [1])
        let id = worksheet.lines[0].id
        let typed = try await worksheet.changing(.editLine(id, try Keyed.tree("a:1000")))
        #expect(typed.sliders.map(\.range) == [try SliderRange(from: "-10", to: "1000")] && typed.lines[0].range == nil)
        let corrected = try await typed.changing(.editLine(id, try Keyed.tree("a:10")))
        #expect(corrected.sliders.map(\.range) == [.starting])
        let moved = try typed.applying(.slide(id, try Self.number("500")))
        #expect(moved.lines[0].range == (try SliderRange(from: "-10", to: "1000")))
        // The range is reached, and not passed.
        #expect(try worksheet.applying(.slide(id, try Self.number("12"))).sliders.map(\.value.text) == ["10"])
    }

    @Test func aRangeIsAStepOfItsOwnAndBringsAValueOutsideItToItsNearerEnd() async throws {
        let worksheet = try await Self.plotted(["a:2", "a*x"], [1])
        let id = worksheet.lines[0].id
        for (lower, upper, value) in [("0", "5", "2"), ("3.5", "5", "3.5"), ("-5", "-1", "-1")] {
            let range = try SliderRange(from: lower, to: upper)
            let history = try History(worksheet).applying(.setRange(id, range))
            #expect(history.present.sliders.map(\.range) == [range] && history.depth == 1)
            #expect(history.present.sliders.map(\.value.text) == [value])
            #expect(history.undone()?.present.sections == worksheet.sections)
        }
        #expect(try History(worksheet).applying(.setRange(id, .starting)) == History(worksheet))
        // Edited to something else and back, the line keeps its range.
        let range = try SliderRange(from: "0", to: "5")
        let away = try await worksheet.applying(.setRange(id, range)).changing(.editLine(id, try Keyed.tree("a:2t")))
        #expect(away.sliders.isEmpty)
        #expect(try away.applying(.editLine(id, try Keyed.tree("a:3"))).sliders.map(\.range) == [range])
        // Widened by what is typed to just the starting range, it is so kept.
        let wide = try worksheet.applying(.setRange(id, try SliderRange(from: "0", to: "10")))
            .applying(.editLine(id, try Keyed.tree("a:-10"))).applying(.slide(id, try Self.number("4")))
        #expect(wide.sliders.map(\.range) == [.starting])
    }

    @Test func deletingTheDefinitionTakesTheSliderAndUndoGivesItBackWithItsRange() async throws {
        let range = try SliderRange(from: "0", to: "5")
        let worksheet = try await Self.plotted(["a:2", "a*x"], [1])
        let id = worksheet.lines[0].id
        let ranged = History(try worksheet.applying(.setRange(id, range)))
        let removed = try ranged.applying(.removeLine(id))
        #expect(removed.present.sliders.isEmpty)
        #expect(throws: ChangeRefusal.noSuchLine(id)) { try removed.applying(.slide(id, .one)) }
        #expect(removed.undone()?.present.sliders == ranged.present.sliders && ranged.present.sliders.count == 1)
        #expect(throws: ChangeRefusal.notASlider(worksheet.lines[1].id)) {
            try worksheet.applying(.slide(worksheet.lines[1].id, .one))
        }
        #expect(throws: ChangeRefusal.notASlider(worksheet.lines[1].id)) {
            try worksheet.applying(.setRange(worksheet.lines[1].id, range))
        }
    }

    /// A value that leaves no curve is one the slider is moved from.
    @Test func aValueOfZeroThatLeavesNoCurveKeepsTheSlider() async throws {
        let worksheet = try await Self.plotted(["a:2", "b:1/a", "b*x", "x/a", "a*x"], [2, 3, 4])
        let id = worksheet.lines[0].id
        let zero = try await worksheet.changing(.slide(id, try Self.number("0")))
        #expect(zero.lines[2].curve == .none(nil) && zero.sliders.map(\.value.text) == ["0"])
        #expect(zero.lines[3].curve == (try PlottedLineTests.height(#"["div","x",0]"#)))
        #expect(zero.lines[4].curve == (try PlottedLineTests.height(#"["mul",0,"x"]"#)))
        let moved = try await zero.changing(.slide(id, try Self.number("2")))
        #expect(moved.lines.map(\.curve) == worksheet.lines.map(\.curve))
    }
}

extension LineState {
    /// Whether the line's answer is `number`, whatever it was asked as.
    fileprivate func isAnswered(_ number: Fraction) -> Bool {
        if case .answered(.number(let found), _) = self { found == number } else { false }
    }
}
