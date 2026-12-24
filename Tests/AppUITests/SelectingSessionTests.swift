import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A selection made by a drag, a double tap or Select reaches the badges:
/// `x² − 1` dragged across whole, then Factor, gives its factors on the
/// next line. Against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SelectingSessionTests {
    @Test func aDragAcrossXSquaredLessOneSelectsItWholeAndFactorGivesItsFactors() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let factors = try SessionTests.structure(#"["mul",["add","x",-1],["add","x",1]]"#)
        let factor = EngineRequest(operation: .factor, expression: meaning, arguments: [])
        let engine = ScriptedEngine(script: [
            factor: .result(EngineResult(EngineResult.Form(factors), check: .unchecked))
        ])
        let session = try SessionTests.typed(SessionTests.squareLessOne, over: engine)
        let line = session.lines[0]
        session.drag(
            line.id, from: Cursor(slot: .root, offset: 0),
            to: Cursor(slot: .root, offset: line.expression.root.nodes.count))
        #expect(session.editor.selection == Selection(slot: .root, range: 0..<line.expression.root.nodes.count))
        session.run(try #require(session.offers.first { $0.badge == "Factor" }))
        await session.settle()
        guard case .maths(let tree) = session.shown.form(of: session.lines[1])?.content else {
            Issue.record("the line beneath shows no maths")
            return
        }
        #expect(try tree.read() == factors)
    }

    @Test func aDoubleTapOnAnotherLineEditsItAndSelectsAndSelectSelectsBesideTheCaret() throws {
        let session = try SessionTests.typed(["1", "execute", "x", "plus", "2"])
        let first = session.lines[0]
        session.doubleTap(first.id, at: Cursor(slot: .root, offset: 1))
        #expect(session.editing == first.id && session.editor.selection == Selection(slot: .root, range: 0..<1))
        session.tap(first.id, at: Cursor(slot: .root, offset: 0))
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 3))
        #expect(session.editor.offersSelect)
        session.selectBesideCaret()
        #expect(session.editor.selection == Selection(slot: .root, range: 2..<3))
        session.doubleTap(LineID(99), at: Cursor(slot: .root, offset: 0))
        #expect(session.editing == session.lines[1].id)
    }

    /// `x < 2`, key by key, from the last pages of the template row.
    @Test func anInequalitySelectedWholeIsOfferedPlotAloneOrSaysThatNoOperationTakesOne() throws {
        let session = try SessionTests.typed(["x", "is less than", "2"])
        #expect(session.noOffers == nil)
        try SessionTests.selectAll(session)
        #expect(session.offers.isEmpty && session.offersPlot && session.noOffers == nil)
        session.plot()
        session.selectBesideCaret()
        try SessionTests.selectAll(session)
        #expect(session.offers.isEmpty && !session.offersPlot)
        #expect(session.noOffers == "No operation takes an inequality.")
        session.select(try #require(session.editor.path.first))
        #expect(session.noOffers == nil)
        let equation = try SessionTests.typed(["x", "equals", "2"])
        try SessionTests.selectAll(equation)
        #expect(equation.noOffers == nil && !equation.offers.isEmpty)
    }
}
