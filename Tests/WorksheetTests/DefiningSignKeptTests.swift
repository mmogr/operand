import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// What the sign after `f(x)` means is kept: no change turns a line it does
/// not itself edit, and a saved worksheet opens as it was.
@Suite(.timeLimit(.minutes(1)))
struct DefiningSignKeptTests {
    private typealias Reading = DefiningSignTests.Reading

    /// What a kind of change does with the sign of a line it carries.
    private enum Carried {
        /// The tree is what a person typed on a line, and its sign is settled.
        case settled
        /// The tree goes in as it is given.
        case asGiven
        /// It carries no tree of a line.
        case noTree
    }

    /// Every kind of change. One that is added does not build until it is
    /// given a place here: if it can carry what a person typed, it settles.
    private static func carried(by change: Change) -> Carried {
        switch change {
        case .editLine: .settled
        // An empty line, which `EXE` starts, or an operation's, which defines nothing.
        case .insertLine: .asGiven
        // The app writes these lines itself: a point as a pair, and `a := 1`.
        case .insertPoint, .plotLine, .slide: .noTree
        case .removeLine, .clear, .moveLine, .insertSection, .retitleSection, .removeSection, .divideSection,
            .unplotLine, .setRange:
            .noTree
        }
    }

    @Test func onlyAnEditSettlesTheSign() throws {
        let worksheet = try Worksheet().pressing(["1", "a:5"])
        let (section, line, slider) = (worksheet.sections[0].id, worksheet.lines[0].id, worksheet.lines[1].id)
        let tree = try Keyed.tree("f(x)=4")
        let origin = Origin(operation: .solve, arguments: [try Typed.structure(#""x""#)], source: line)
        let one = EngineResult.Form(try Typed.structure("1"))
        let changes: [(Change, holds: NodeKind?)] = [
            (.editLine(line, tree), .defines),
            (.insertLine(tree, origin: nil, section: section, index: 0), .equals),
            (.insertLine(tree, origin: origin, section: section, index: 1), .equals),
            (.insertPoint(across: one, height: one, below: line), nil),
            (.slide(slider, try #require(PlainNumber(text: "2"))), nil),
        ]
        for (change, sign) in changes {
            let after = try worksheet.applying(change)
            let held = after.lines.first { $0.expression.functionHead != nil }?.expression.root.nodes[2].kind
            #expect(held == sign, "\(change)")
            switch Self.carried(by: change) {
            case .settled: #expect(sign == .defines, "\(change)")
            case .asGiven: #expect(sign == .equals, "\(change)")
            case .noTree: #expect(sign == nil, "\(change)")
            }
        }
        // A line an operation made is no definition, edited or not.
        let made = try worksheet.applying(changes[2].0)
        let edited = try made.pressing("~=", on: made.lines[1].id, from: Cursor(slot: .root, offset: 3))
        #expect(edited.lines[1].expression.root.nodes[2].kind == .equals)
    }

    /// Lines deleted, moved, inserted, divided, joined, undone and edited, at
    /// random and from a seed. Read each time from the lines above, as the sign
    /// is not, some hundreds of lines would have turned.
    @Test func noLineThatWasNotItselfEditedTurns() throws {
        let pool = [
            "f(x)=x^2", "f(x)=4", "f(x)=x^3", "g(x)=x+1", "g(x)=f(x)", "f(2)", "g(3)+1", "f(x,y)=x", "f(2)=4", "a:3",
            "f:3", "y=f(x)", "f(x):x", "f(x)<4",
        ]
        var random = SeededGenerator(seed: 20_261_230)
        var (changes, looked, turnedByContext) = (0, 0, 0)
        for _ in 0..<80 {
            let typed = try (0..<5).map { _ in try #require(pool.randomElement(using: &random)) }
            var history = History(try Worksheet().pressing(typed))
            for _ in 0..<12 {
                let present = history.present
                guard let (next, edited) = try Self.changed(history, pool, &random) else { continue }
                changes += 1
                let (was, now) = (Self.byContext(present), Self.byContext(next.present))
                for after in next.present.lines where after.id != edited {
                    guard let before = present.line(after.id) else { continue }
                    looked += 1
                    #expect(after.expression == before.expression)
                    let pair = [Reading(before), Reading(after)]
                    #expect(
                        pair != [.defines, .equation] && pair != [.equation, .defines], "\(present) \(next.present)")
                    if let one = was[after.id], let two = now[after.id], one != two { turnedByContext += 1 }
                }
                history = next
            }
        }
        #expect(changes > 600 && looked > 2_500 && turnedByContext > 100)
    }

    /// `history` after one change drawn from `random`, and the line it edits,
    /// or `nil` where the one drawn cannot be made. An undo edits the line
    /// that the step it takes back did, if it did.
    private static func changed(
        _ history: History, _ pool: [String], _ random: inout SeededGenerator
    ) throws -> (History, edited: LineID?)? {
        let present = history.present
        let line = try #require(present.lines.randomElement(using: &random))
        switch Int.random(in: 0..<8, using: &random) {
        case 0 where present.lineCount > 1: return (try history.applying(.removeLine(line.id)), nil)
        case 1:
            let section = try #require(present.sections.randomElement(using: &random))
            let index = Int.random(in: 0...section.lines.count { $0.id != line.id }, using: &random)
            return (try history.applying(.moveLine(line.id, section: section.id, index: index)), nil)
        case 2:
            let index = Int.random(in: 0...(try #require(present.sections.last)).lines.count, using: &random)
            let keys = try #require(pool.randomElement(using: &random))
            return (History(try present.pressing([keys], at: index)), nil)
        case 3 where present.sections.count < 3: return (try history.applying(.divideSection(before: line.id)), nil)
        case 4 where present.sections.count > 1:
            return (try history.applying(.removeSection(present.sections[1].id)), nil)
        case 5:
            guard let undone = history.undone() else { return nil }
            let edited = undone.present.lines.first { line in
                present.line(line.id).map { $0.expression != line.expression } ?? false
            }
            return (undone, edited?.id)
        case 6:
            return (try Self.editing(line.id, "1", from: nil, history), line.id)
        case 7 where !line.expression.root.nodes.isEmpty:
            let name = try #require(["f", "g", "h"].randomElement(using: &random))
            return (try Self.editing(line.id, "~" + name, from: Cursor(slot: .root, offset: 1), history), line.id)
        default: return nil
        }
    }

    /// `history` with `keys` typed on the line `id`, as one step.
    private static func editing(
        _ id: LineID, _ keys: String, from place: Cursor?, _ history: History
    ) throws -> History {
        let edited = try #require(try history.present.pressing(keys, on: id, from: place).line(id))
        return try history.applying(.editLine(id, edited.expression))
    }

    /// Whether each line that starts as `f(x) =` is the first of its section
    /// that does: what it would mean if it were read from the lines above.
    private static func byContext(_ worksheet: Worksheet) -> [LineID: Bool] {
        var isFirst: [LineID: Bool] = [:]
        for section in worksheet.sections {
            var known: Set<Name> = []
            for line in section.lines {
                if let name = line.expression.functionHead { isFirst[line.id] = known.insert(name).inserted }
            }
        }
        return isFirst
    }

    @Test func withItsDefinitionGoneAnEquationIsRefusedAndUndoGivesItBack() async throws {
        let worksheet = await (try Worksheet().pressing(["f(x)=x^2", "f(x)=4", "f(3)"])).settled
        let deleted = try History(worksheet).applying(.removeLine(worksheet.lines[0].id))
        let refused = await DefiningSignTests.readings(deleted.present)
        #expect(refused[0] == .says("No line above defines f. To define it here, delete the = and type it again."))
        #expect(FunctionTests.unreadable(deleted.present.lines[1].state) == .nameBeforeBrackets)
        #expect(deleted.undone()?.present.lines == worksheet.lines)
        let moved = try worksheet.applying(
            .moveLine(worksheet.lines[0].id, section: worksheet.sections[0].id, index: 2))
        #expect(await DefiningSignTests.readings(moved)[0] == .says("f is defined on a line below this one."))
    }

    /// A worksheet an earlier app saved opens with every tree as it was, and
    /// a line refused then defines nothing now.
    @Test(arguments: ["1", "2", "3", "4", "4-remarks", "4-functions", "5", "6", "7", "8"])
    func everySavedFixtureKeepsItsTrees(_ version: String) throws {
        let bytes = try CommittedFile.bytes("fixtures/worksheet-version-\(version).json")
        let opened = try Worksheet(saved: bytes)
        let text = SavedExample.text(bytes)
        for line in opened.lines {
            let tree = SavedExample.text(line.expression.encoded)
            #expect(text.contains(tree), "\(version) \(line.id)")
        }
        let last = try #require(opened.sections.last).id
        let changed = try opened.applying(.insertLine(.empty, origin: nil, section: last, index: 0))
        #expect(changed.lines.filter { opened.line($0.id) != nil }.map(\.expression) == opened.lines.map(\.expression))
    }

    /// `fixtures/worksheet-version-4-functions.json` is as an app that refused
    /// `g(x) = 2` with g not defined saved it.
    @Test func aSavedWorksheetWithFunctionsMeansWhatItDid() async throws {
        let bytes = try CommittedFile.bytes("fixtures/worksheet-version-4-functions.json")
        let opened = try Worksheet(saved: bytes)
        #expect(
            await DefiningSignTests.readings(opened) == [
                .defines, .equation, .other,
                .says("No line above defines g. To define it here, delete the = and type it again."),
                .says("f is defined on a line below this one."), .defines,
            ])
        #expect(FunctionTests.value(of: await opened.settled.lines[2].state) == (try Typed.number("9")))
        #expect(try opened.saved() == bytes)
    }
}
