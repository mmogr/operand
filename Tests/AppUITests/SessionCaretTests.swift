import ExpressionCore
import Keypad
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A step undone puts the caret where it was before the step, and one redone where it
/// was after it, in the line that was edited then, whatever the lines hold.
@MainActor struct SessionCaretTests {
    private struct Place: Hashable {
        // periphery:ignore - a place is only compared, which Hashable does
        let line: LineID
        let cursor: Cursor

        @MainActor init(_ session: Session) { (line, cursor) = (session.editing, session.editor.cursor) }
    }

    private static func typed(_ names: String) throws -> Session {
        try SessionTests.typed(names.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
    }

    /// The next key types where the one that was undone did.
    @Test(arguments: [
        ("fraction, 1, next slot, 2", "3"), ("x, power, 2", "1"), ("matrix, 1, next slot, 2", "7"),
        ("f of x, equals, x", "2"), ("square root, x", "2"), ("definite integral, 0", "1"),
    ])
    func aKeyUndoneAndPressedAgainIsTypedWhereItWas(keys: String, key: String) throws {
        let session = try Self.typed(keys)
        let action = try LineTests.key(key)
        session.press(action)
        let (tree, after) = (session.editor.tree, Place(session))
        session.moveCaret(by: -9)
        session.undo()
        session.press(action)
        #expect(session.editor.tree.hasSameContent(as: tree) && session.editor.cursor == after.cursor, "\(keys)")
    }

    /// The keypad goes back to the line the step was made in, and its section unfolds.
    @Test func aStepMadeInAnotherLineTakesTheKeypadBackThere() throws {
        let session = try Self.typed("1, 2, execute, section divider, 7")
        let (first, last) = (session.lines[0].id, session.lines[1].id)
        session.tap(first, at: Cursor(slot: .root, offset: 1))
        session.press(try LineTests.key("5"))
        session.tap(last, at: Cursor(slot: .root, offset: 0))
        session.toggle(session.history.present.sections[0].id)
        session.undo()
        #expect(session.editing == first && session.editor.cursor == Cursor(slot: .root, offset: 1))
        #expect(!session.folding.isFolded(session.history.present.sections[0].id))
        session.tap(last, at: Cursor(slot: .root, offset: 0))
        session.redo()
        #expect(session.editing == first && session.editor.cursor == Cursor(slot: .root, offset: 2))
    }

    /// A drag is one step: before it the caret is where it was, after it at the end of
    /// what the slider's last value typed.
    @Test func aDragOfTheEditedLinesSliderIsUndoneToWhereTheCaretWas() throws {
        let session = try Self.typed("a, defined as, 5")
        let id = session.lines[0].id
        session.tap(id, at: Cursor(slot: .root, offset: 1))
        let before = Place(session)
        session.startSliding(id)
        for value in ["6", "7.25"] { session.slide(to: try #require(PlainNumber(text: value))) }
        session.endSliding()
        let after = Place(session)
        #expect(after.cursor == session.lines[0].expression.places.last)
        session.undo()
        #expect(Place(session) == before)
        session.redo()
        #expect(Place(session) == after)
    }

    /// What is typed in place of a name has a caret of its own, which no line has.
    @Test func anOperationWithAReplacementIsUndoneToTheLineActedOn() throws {
        let session = try Self.typed("x, plus, 1")
        try SessionTests.selectAll(session)
        let before = Place(session)
        session.run(try #require(session.offers.first { $0.badge == "Substitute for x" }))
        for key in ["fraction", "2", "next slot", "3", "execute"] { session.press(try LineTests.key(key)) }
        #expect(session.lines.count == 2 && session.replacing == nil)
        session.undo()
        #expect(session.lines.count == 1 && Place(session) == before)
    }

    /// Keys, tools, operations, sliders, lines taken away, dividers and titles, drawn over
    /// several lines, with steps undone and redone among them and the caret moved after.
    @Test func eachDrawnStepUndoneAndRedoneLeavesTheTreeAndTheCaretAsTheyWere() throws {
        var seen: Set<String> = []
        var walked = 0
        for seed in UInt64(1)...16 {
            var random = SeededGenerator(seed: seed)
            let session = try Self.typed("a, defined as, 5, execute, f of x, equals, x, execute, a, times, x")
            session.selectLine()
            session.plot()
            // The caret before and after the step that came to each depth.
            var steps: [Int: (before: Place, after: Place)] = [:]
            for _ in 0..<120 {
                try Self.move(session, &random)
                let (made, depth, before) = (session.history.stepsMade, session.history.depth, Place(session))
                let name = try Self.act(session, &random)
                #expect(session.editor.tree == session.history.present.line(session.editing)?.expression, "\(name)")
                // A slider moved back to where it was takes its step back.
                if session.history.stepsMade != made, session.history.depth > depth {
                    seen.insert(name)
                    steps[session.history.depth] = (before, Place(session))
                }
                try Self.move(session, &random)
                let back = Int.random(in: 0...3, using: &random)
                for _ in 0..<back where steps[session.history.depth] != nil && session.canUndo {
                    let step = steps[session.history.depth]
                    session.undo()
                    #expect(Place(session) == step?.before, "seed \(seed) \(name)")
                    walked += 1
                }
                for _ in 0..<Int.random(in: 0...back, using: &random) where session.canRedo {
                    try Self.move(session, &random)
                    session.redo()
                    #expect(Place(session) == steps[session.history.depth]?.after, "seed \(seed) \(name)")
                    walked += 1
                }
                #expect(session.carets.count <= History.maximumSteps)
            }
        }
        #expect(walked > 1_000 && seen == Set(Self.acts.map(\.name)), "\(seen.sorted())")
    }

    /// Moves the caret in its line, or to another.
    private static func move(_ session: Session, _ random: inout SeededGenerator) throws {
        if Bool.random(using: &random), let line = session.lines.randomElement(using: &random) {
            session.tap(line.id, at: try #require(line.expression.places.randomElement(using: &random)))
        }
        session.moveCaret(by: Int.random(in: -4...4, using: &random))
    }

    private static let keys = [
        "x", "2", "plus", "equals", "is less than", "fraction", "power", "square root", "matrix", "f of x", "backspace",
        "next slot",
    ]

    private typealias Act = @MainActor (Session, inout SeededGenerator) throws -> Void

    /// What can make a step, by name.
    private static let acts: [(name: String, act: Act)] = [
        ("key", { $0.press(try LineTests.key(try #require(keys.randomElement(using: &$1)))) }),
        ("brace", { session, _ in session.press(KeyTable.system.action) }),
        ("execute", { session, _ in session.press(try LineTests.key("execute")) }),
        ("divider", { session, _ in session.press(try LineTests.key("section divider")) }),
        ("delete", { $0.delete(try #require($0.lines.randomElement(using: &$1)).id) }),
        ("clear", { if Int.random(in: 0..<4, using: &$1) == 0 { $0.clear() } }),
        ("empty", { session, _ in session.emptyLine() }),
        ("tool", { $0.apply(try #require([MatrixEdit.addRow, .addColumn, .removeRow].randomElement(using: &$1))) }),
        (
            "title",
            { session, _ in session.retitle(session.history.present.sections[0].id, "\(session.lines.count)") }
        ),
        ("operation", operate), ("operation", operate), ("slider", slide), ("slider", slide),
        (
            "plot",
            { session, _ in
                session.selectLine()
                session.plot()
            }
        ),
        (
            "over a selection",
            { session, _ in
                session.selectLine()
                session.press(try LineTests.key("brackets"))
            }
        ),
    ]

    private static func operate(_ session: Session, _ random: inout SeededGenerator) throws {
        session.selectLine()
        if let offer = session.offers.randomElement(using: &random) { session.run(offer) }
        guard session.replacing != nil else { return }
        for key in ["2", "execute"] { session.press(try LineTests.key(key)) }
        session.cancelReplacement()
    }

    private static func slide(_ session: Session, _ random: inout SeededGenerator) throws {
        guard let slider = session.history.present.sliders.randomElement(using: &random) else { return }
        session.startSliding(slider.id)
        for value in 1...3 { session.slide(to: try #require(PlainNumber(text: "\(value).5"))) }
        session.endSliding()
    }

    /// Does something that can make a step, and gives what.
    private static func act(_ session: Session, _ random: inout SeededGenerator) throws -> String {
        let isKey = Int.random(in: 0..<3, using: &random) == 0
        let drawn = isKey ? acts[0] : try #require(acts.randomElement(using: &random))
        try drawn.act(session, &random)
        return drawn.name
    }
}
