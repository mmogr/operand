import EngineInterface
import ExpressionCore
import Keypad
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A limit from one side is typed with the keys there are: the target, the
/// power key and a sign. The line reads as the limit from that side, is
/// offered Limit, and shows the engine's answer.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct OneSidedLimitSessionTests {
    /// The limit of 1/x as x approaches 0, with `sign` raised after the 0.
    private static func keys(_ sign: String) -> [String] {
        [
            "limit", "x", "next slot", "0", "power", sign, "next slot", "next slot", "fraction", "1", "next slot", "x",
        ]
    }

    @Test func theTargetThenThePowerKeyThenASignTypesALimitFromThatSide() throws {
        for (sign, head) in [("plus", "limit-right"), ("minus", "limit-left")] {
            let read = try SessionTests.structure(#"["\#(head)",["div",1,"x"],"x",0]"#)
            #expect(try LineTests.typed(Self.keys(sign)).tree.read() == read, "\(head)")
        }
        let both = ["limit", "x", "next slot", "0", "next slot", "fraction", "1", "next slot", "x"]
        let read = try SessionTests.structure(#"["limit",["div",1,"x"],"x",0]"#)
        #expect(try LineTests.typed(both).tree.read() == read)
    }

    /// A target as it is typed, the power key raising the sign over its
    /// last operand, with what it approaches and how it is read aloud.
    private struct TypedTarget {
        let keys: [KeyAction]
        let approached: String
        let spoken: String
    }

    /// No key types ∞, so it is inserted as a suggestion would insert it.
    private static func typedTargets() throws -> [TypedTarget] {
        let infinity = KeyAction.edit(.insert(.constant(.infinity)))
        return [
            TypedTarget(keys: try ["minus", "2"].map(LineTests.key), approached: "-2", spoken: "negative 2"),
            TypedTarget(
                keys: try ["y", "plus", "1"].map(LineTests.key), approached: #"["add","y",1]"#, spoken: "y plus 1"),
            TypedTarget(
                keys: try ["2", "pi"].map(LineTests.key), approached: #"["mul",2,["constant","pi"]]"#, spoken: "2 pi"),
            TypedTarget(
                keys: try ["pi", "divide", "2"].map(LineTests.key), approached: #"["div",["constant","pi"],2]"#,
                spoken: "pi over 2"),
            TypedTarget(
                keys: [try LineTests.key("minus"), infinity], approached: #"["mul",-1,["constant","infinity"]]"#,
                spoken: "negative infinity"),
        ]
    }

    @Test func aRaisedSignAfterANegativeOrCompoundTargetIsReadSpokenSavedAndOpenedAgain() throws {
        for target in try Self.typedTargets() {
            let (approached, spoken) = (target.approached, target.spoken)
            let keys =
                try ["limit", "x", "next slot"].map(LineTests.key) + target.keys
                + (try ["power", "plus", "next slot", "next slot", "x"].map(LineTests.key))
            var line = Line()
            for key in keys { line.press(key) }
            let read = try SessionTests.structure(#"["limit-right","x","x",\#(approached)]"#)
            #expect(try line.tree.read() == read, "\(spoken)")
            #expect(line.tree.spokenForm() == "the limit as x approaches \(spoken) from the right of x")
            // Saved as it was typed, it opens again as the same tree.
            let worksheet = Worksheet()
            let held = try worksheet.applying(
                .insertLine(line.tree, origin: nil, section: worksheet.sections[0].id, index: 0))
            let opened = try Worksheet(saved: try held.saved())
            #expect(opened.sections[0].lines.map(\.expression) == [line.tree], "\(spoken)")
            #expect(try opened.sections[0].lines[0].expression.read() == read, "\(spoken)")
            // Written back from what it means, it reads to the same.
            #expect(try ExpressionTree(writing: read, ids: IdentitySource()).read() == read, "\(spoken)")
        }
    }

    @Test func aLimitFromTheRightIsOfferedLimitAndShowsItsAnswerAndIsReadAloudWithItsSide() async throws {
        let line = try LineTests.typed(Self.keys("plus"))
        let meaning = try line.tree.read()
        #expect(line.tree.spokenForm() == "the limit as x approaches 0 from the right of 1 over x, end limit")
        let limit = EngineRequest(operation: .limit, expression: meaning, arguments: [])
        let infinity = EngineResult(EngineResult.Form(.constant(.infinity)), check: .unchecked)
        let session = try SessionTests.typed(
            Self.keys("plus"), over: ScriptedEngine(script: [limit: .result(infinity)]))
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Limit" }))
        await session.settle()
        let made = session.lines[1]
        #expect(made.origin?.operation == .limit)
        #expect(try made.expression.read() == meaning)
        #expect(session.shown.form(of: made)?.content == .maths(try SessionTests.tree(#"["constant","infinity"]"#)))
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
