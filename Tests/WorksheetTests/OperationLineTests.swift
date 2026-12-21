import EngineInterface
import ExpressionCore
import Testing

@testable import Operations
@testable import Worksheet

/// A tap on a badge adds a line beneath the line acted on, holding what the
/// selection means and made by the operation, and leaves that line as it
/// was; one step undoes it.
struct OperationLineTests {
    /// A worksheet with a line typed for each expression, and the whole of
    /// the first line selected.
    static func typed(_ expressions: String...) throws -> (worksheet: Worksheet, whole: Selection) {
        var worksheet = Worksheet()
        for expression in expressions {
            worksheet = try worksheet.applying(
                .insertLine(
                    try Typed.tree(expression), origin: nil, section: worksheet.sections[0].id,
                    index: worksheet.lines.count))
        }
        return (worksheet, Selection(slot: .root, range: 0..<worksheet.lines[0].expression.root.nodes.count))
    }

    /// The badge with `text` offered on `selection` of `line`.
    static func offer(_ text: String, on selection: Selection, of line: Line) throws -> Offer {
        let level = try #require(line.expression.path(from: selection).first)
        return try #require(OperationTable.offers(for: level).first { $0.badge == text })
    }

    @Test func aBadgeAddsALineBeneathMadeByItsOperationAndLeavesTheLineActedOnAsItWas() throws {
        let (worksheet, whole) = try Self.typed(#"["add",["pow","x",2],-1]"#, "7")
        let source = worksheet.lines[0]
        let factor = try Self.offer("Factor", on: whole, of: source)
        let made = try worksheet.applying(try worksheet.operating(factor, on: whole, in: source.id))
        #expect(made.lines.count == 3)
        #expect(made.lines[0] == source)
        let line = made.lines[1]
        #expect(line.origin == Origin(operation: .factor, arguments: [], source: source.id))
        let meaning = try Typed.structure(#"["add",["pow","x",2],-1]"#)
        #expect(try line.expression.read() == meaning)
        #expect(line.state == .waiting(EngineRequest(operation: .factor, expression: meaning, arguments: [])))
        #expect(made.lines[2].expression == worksheet.lines[1].expression)
    }

    @Test func aSecondBadgeGoesBeneathTheLinesTheFirstMade() throws {
        let (worksheet, whole) = try Self.typed(#"["add",["pow","x",2],-1]"#, "7")
        let source = worksheet.lines[0]
        var made = worksheet
        for badge in ["Factor", "Differentiate by x"] {
            made = try made.applying(
                try made.operating(try Self.offer(badge, on: whole, of: source), on: whole, in: source.id))
        }
        #expect(made.lines.map(\.origin?.operation) == [nil, .factor, .differentiate, nil])
        #expect(made.lines[2].origin?.arguments == [try Typed.structure(#""x""#)])
    }

    @Test func aTermIsTheLineItMeansInTheWholeLinesReading() throws {
        let (worksheet, _) = try Self.typed(#"["add",["mul",2,"x"],["mul",-3,"y"]]"#)
        let source = worksheet.lines[0]
        let nodes = source.expression.root.nodes
        let term = Selection(slot: .root, range: (nodes.count - 2)..<nodes.count)
        let level = try #require(source.expression.path(from: term).first)
        #expect(level.meaning == (try Typed.structure(#"["mul",-3,"y"]"#)))
        let offer = try Self.offer("Differentiate by y", on: term, of: source)
        let made = try worksheet.applying(try worksheet.operating(offer, on: term, in: source.id))
        #expect(try made.lines[1].expression.read() == level.meaning)
    }

    @Test func aBadgeNotOfferedOrASelectionNotInTheLineIsRefused() throws {
        let (worksheet, whole) = try Self.typed(#"["add",["pow","x",2],-1]"#)
        let source = worksheet.lines[0]
        let factor = try Self.offer("Factor", on: whole, of: source)
        let solve = Offer(operation: .solve, arguments: [try Typed.structure(#""x""#)], badge: "Solve for x")
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.operating(solve, on: whole, in: source.id) }
        let outside = Selection(slot: .root, range: 0..<99)
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.operating(factor, on: outside, in: source.id) }
        #expect(throws: ChangeRefusal.noSuchLine(LineID(99))) {
            try worksheet.operating(factor, on: whole, in: LineID(99))
        }
        let (unread, _) = try Self.typed(#"["add",1,2]"#)
        let unfinished = try unread.applying(.editLine(unread.lines[0].id, try Typed.unfinished()))
        #expect(throws: ChangeRefusal.notOffered) {
            try unfinished.operating(factor, on: Selection(slot: .root, range: 0..<2), in: unread.lines[0].id)
        }
    }

    @Test func aBadgeOnAFullWorksheetIsRefusedAndLeavesItAsItWas() throws {
        var (worksheet, whole) = try Self.typed(#"["add",["pow","x",2],-1]"#)
        let source = worksheet.lines[0]
        while worksheet.lines.count < Worksheet.maximumLines {
            worksheet = try worksheet.applying(
                .insertLine(.empty, origin: nil, section: worksheet.sections[0].id, index: worksheet.lines.count))
        }
        let change = try worksheet.operating(try Self.offer("Factor", on: whole, of: source), on: whole, in: source.id)
        #expect(throws: ChangeRefusal.tooManyLines) { try History(worksheet).applying(change) }
    }

    @Test func oneUndoTakesTheLineABadgeMadeAway() throws {
        let (worksheet, whole) = try Self.typed(#"["add",["pow","x",2],-1]"#)
        let source = worksheet.lines[0]
        let change = try worksheet.operating(try Self.offer("Factor", on: whole, of: source), on: whole, in: source.id)
        let made = try History(worksheet).applying(change)
        #expect(made.present.lines.count == 2)
        let undone = try #require(made.undone())
        #expect(undone.present.sections == worksheet.sections)
        #expect(try #require(undone.redone()).present.sections == made.present.sections)
    }
}
