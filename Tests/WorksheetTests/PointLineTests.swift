import EngineInterface
import ExpressionCore
import Testing

@testable import Operations
@testable import Worksheet

/// A point of the graph is held by a line of its own, as a pair of its
/// coordinates, each exact or rounded as it was given, and a rounded one is
/// never shown or used as exact while it is the number that was given.
struct PointLineTests {
    private static func exact(_ expression: String) throws -> EngineResult.Form {
        .init(try Typed.structure(expression))
    }

    /// 0.739085133215160641655312087673, the root of cos x = x.
    private static func rounded() throws -> EngineResult.Form {
        .init(try Typed.structure(#"["decimal",739085133215160641655312087673,30]"#), isApproximate: true)
    }

    /// Lines for a curve and one beneath it, with the point between them.
    private static func holding(
        _ across: EngineResult.Form, _ height: EngineResult.Form
    ) throws -> (worksheet: Worksheet, line: Line) {
        let (typed, _) = try OperationLineTests.typed(#"["add",["pow","x",2],-2]"#, "7")
        let worksheet = try typed.applying(.insertPoint(across: across, height: height, below: typed.lines[0].id))
        #expect(worksheet.lines.count == 3)
        return (worksheet, worksheet.lines[1])
    }

    @Test func aPointIsAPairStraightBelowItsCurvesLine() throws {
        let (worksheet, line) = try Self.holding(try Self.exact(#"["sqrt",2]"#), try Self.exact("0"))
        #expect(try line.expression.read() == (try Typed.structure(#"["tuple",["sqrt",2],0]"#)))
        #expect(line.state == .asTyped)
        #expect(line.isFromTheGraph && line.rounded.isEmpty)
        #expect(worksheet.lines[2].expression == (try Typed.tree("7")))
    }

    @Test func aRoundedCoordinateIsHeldToTheDigitsAnAnswerIsShownWithAndSaidToBeRounded() throws {
        let (_, line) = try Self.holding(try Self.rounded(), try Self.exact("0"))
        #expect(try line.expression.read() == (try Typed.structure(#"["tuple",["decimal",7390851332,10],0]"#)))
        #expect(line.rounded == [try #require(line.expression.bracketedItems.first?.first).id])
        #expect(
            line.expression.spokenForm(rounded: line.rounded)
                == "open bracket approximately 0 point 7 3 9 0 8 5 1 3 3 2 comma 0 close bracket")
        let (_, other) = try Self.holding(try Self.exact("0"), try Self.rounded())
        #expect(other.rounded == [try #require(other.expression.bracketedItems.last?.first).id])
    }

    /// On a curve that uses a rounded value the engine gives each coordinate
    /// as approximate, a whole number and a fraction among them.
    @Test func aRoundedCoordinateThatIsAFractionIsShownAsADecimal() throws {
        let third = EngineResult.Form(try Typed.structure(#"["div",-1,3]"#), isApproximate: true)
        let two = EngineResult.Form(try Typed.structure("2"), isApproximate: true)
        let (_, line) = try Self.holding(third, two)
        #expect(try line.expression.read() == (try Typed.structure(#"["tuple",["decimal",-3333333333,10],2]"#)))
        #expect(line.rounded.count == 2)
    }

    /// The table offers nothing on a plain decimal, so the rounded coordinate
    /// here is one it does offer badges on.
    @Test func aRoundedCoordinateOffersNoBadgeAndAnExactOneBesideItDoes() throws {
        let root = #"["sqrt",2]"#
        let rounded = EngineResult.Form(try Typed.structure(root), isApproximate: true)
        let (worksheet, line) = try Self.holding(rounded, try Self.exact(root))
        let contents = SlotReference.slot(.contents, template: line.expression.root.nodes[0].id)
        let (first, second) = (Selection(slot: contents, range: 0..<1), Selection(slot: contents, range: 2..<3))
        let offers = try [first, second].map { selection in
            line.offers(for: try #require(line.expression.path(from: selection).first))
        }
        #expect(offers[0].isEmpty)
        #expect(offers[1].map(\.badge).contains("Approximate"))
        #expect(throws: ChangeRefusal.notOffered) { try worksheet.operating(offers[1][0], on: first, in: line.id) }
        _ = try worksheet.operating(offers[1][0], on: second, in: line.id)

    }

    /// The line's text, as it is typed with the caret at its end.
    private static func edited(_ worksheet: Worksheet, _ nodes: [Node]) throws -> Line {
        let line = worksheet.lines[1]
        let brackets = Node(id: line.expression.root.nodes[0].id, kind: .brackets(Slot(nodes)))
        let tree = try ExpressionTree(root: Slot([brackets]))
        return try worksheet.applying(.editLine(line.id, tree)).lines[1]
    }

    private static func contents(_ line: Line) throws -> [Node] {
        guard case .brackets(let held) = try #require(line.expression.brackets).kind else { return [] }
        return held.nodes
    }

    @Test func aRoundedCoordinateIsMarkedWhileItIsTheNumberTheGraphGave() throws {
        let (worksheet, line) = try Self.holding(try Self.rounded(), try Self.rounded())
        let nodes = try Self.contents(line)
        let comma = try #require(nodes.firstIndex { $0.kind == .comma })
        let (five, zero) = (
            Node(id: NodeID(901), kind: .digit(Digit(5)!)), Node(id: NodeID(902), kind: .digit(Digit(0)!))
        )
        let six = Node(id: NodeID(904), kind: .digit(Digit(6)!))
        // A change to one says nothing of the other.
        let across = try Self.edited(worksheet, Array(nodes[..<comma]) + [five] + nodes[comma...])
        #expect(across.rounded == [nodes[comma + 1].id] && across.isFromTheGraph)
        let both = try Self.edited(worksheet, Array(nodes[..<comma]) + [five] + nodes[comma...] + [six])
        #expect(both.rounded.isEmpty && !both.isFromTheGraph)
        // A key taken back leaves it as it was, as does a last zero.
        let after = try worksheet.applying(.editLine(line.id, both.expression)).applying(
            .editLine(line.id, line.expression))
        #expect(after.lines[1].rounded == line.rounded && line.rounded.count == 2)
        #expect(try Self.edited(worksheet, nodes + [zero]).rounded.count == 2)
        // No longer a pair.
        let three = try Self.edited(worksheet, nodes + [Node(id: NodeID(903), kind: .comma), five])
        #expect(three.rounded.isEmpty && !three.isFromTheGraph)
        // Emptied and typed again it is a line typed.
        let emptied = try worksheet.applying(.editLine(line.id, .empty)).applying(.editLine(line.id, line.expression))
        #expect(emptied.lines[1].rounded.isEmpty && !emptied.lines[1].isFromTheGraph)
    }

    /// A worksheet whose second line, a point with a rounded coordinate, is
    /// edited to define `defined` as it, and a line for each of `uses`.
    private static func defining(_ defined: String, _ uses: String...) throws -> Worksheet {
        let (typed, _) = try OperationLineTests.typed("7")
        var worksheet = try typed.applying(
            .insertPoint(across: try Self.rounded(), height: try Self.exact("0"), below: typed.lines[0].id))
        let pair = #"["tuple",["decimal",7390851332,10],0]"#
        worksheet = try worksheet.applying(
            .editLine(worksheet.lines[1].id, try Typed.tree(#"["define",\#(defined),\#(pair)]"#)))
        for use in uses {
            worksheet = try worksheet.applying(
                .insertLine(
                    try Typed.tree(use), origin: nil, section: worksheet.sections[0].id, index: worksheet.lines.count))
        }
        return worksheet
    }

    @Test func aNameDefinedAsAPointWithARoundedCoordinateShowsSoAndCannotBeUsed() throws {
        let uses = [#""p""#, #"["add","p",1]"#, #"["tuple","p",1]"#, #"["define","q","p"]"#]
        let worksheet = try Self.defining(#""p""#, uses[0], uses[1], uses[2], uses[3], #""q""#)
        let line = worksheet.lines[1]
        #expect(line.rounded.count == 1 && line.isFromTheGraph)
        #expect(
            line.expression.spokenForm(rounded: line.rounded)
                == "p is defined as open bracket approximately 0 point 7 3 9 0 8 5 1 3 3 2 comma 0 close bracket")
        let name = try VariableTests.name("p")
        for use in worksheet.lines[2...5] { #expect(use.state == .refused(.holdsRounded(name))) }
        #expect(worksheet.lines[6].state == .refused(.inputFailed(try VariableTests.name("q"))))
        #expect(
            worksheet.lines[2].state.sentence
                == "The name p is a point with a rounded number, so it cannot be used here.")
        #expect(worksheet.variables[0].names.first?.value?.isApproximate == true)
        let read = try Worksheet(saved: try worksheet.saved())
        #expect(read.lines[1].rounded == line.rounded && read.lines[2].state == worksheet.lines[2].state)
    }

    @Test func aFunctionDefinedAsAPointWithARoundedCoordinateCannotBeCalled() throws {
        let worksheet = try Self.defining(#"["f","x"]"#, #"["f",1]"#)
        #expect(worksheet.lines[1].rounded.count == 1)
        #expect(worksheet.lines[2].state == .refused(.holdsRounded(try VariableTests.name("f"))))
    }

    @Test func aPointIsOneStepToUndoAndSoIsEmptyingItsLine() throws {
        let (typed, _) = try OperationLineTests.typed("7")
        let added = try History(typed).applying(
            .insertPoint(across: try Self.rounded(), height: try Self.exact("0"), below: typed.lines[0].id))
        let line = added.present.lines[1]
        let edited = try added.applying(.editLine(line.id, .empty))
        #expect(edited.present.lines[1].point == nil)
        #expect(edited.undone()?.present.lines[1].rounded == line.rounded)
        #expect(edited.undone()?.undone()?.present.lines.count == 1)
        let back = try #require(edited.undone()?.undone()?.redone())
        #expect(back.present.lines[1].point == line.point)
        #expect(back.redone()?.present.lines[1].point == nil)
    }

    @Test func aPointKeepsWhatIsRoundedAsItsLineMoves() throws {
        let (worksheet, line) = try Self.holding(try Self.rounded(), try Self.exact("0"))
        let moved = try worksheet.applying(.divideSection(before: line.id))
            .applying(.moveLine(line.id, section: worksheet.sections[0].id, index: 0))
        #expect(moved.lines[0].point == line.point && moved.lines[0].rounded == line.rounded)
    }

    /// Without its mark a rounded coordinate would be read as exact, so a
    /// mark that is not one refuses the file.
    @Test func aSavedMarkThatIsNotOneRefusesTheFile() throws {
        let (worksheet, _) = try Self.holding(try Self.rounded(), try Self.exact("0"))
        let saved = SavedExample.text(try worksheet.saved())
        #expect(try Worksheet(saved: SavedExample.bytes(saved)).lines[1].point == worksheet.lines[1].point)
        let given = #"[{"value":["decimal",7390851332,10],"rounded":true},{"value":0,"rounded":false}]"#
        for mark in [
            "[]", given.replacing("true", with: "1"), given.replacing(#","rounded":false"#, with: ""),
            given.replacing("0,", with: "?,"), String(given.dropLast()) + #",{"value":0,"rounded":true}]"#,
        ] {
            let planted = saved.replacing(given, with: mark)
            #expect(planted != saved)
            #expect(SavedExample.refusal(SavedExample.bytes(planted)) == "unreadable")
        }
        // Kept while a rounded coordinate might come back, and only then.
        let edited = try Worksheet(
            saved: try worksheet.applying(.editLine(worksheet.lines[1].id, try Typed.tree("7"))).saved())
        #expect(
            try edited.applying(.editLine(edited.lines[1].id, worksheet.lines[1].expression)).lines[1].rounded.count
                == 1)
        let (exact, line) = try Self.holding(try Self.exact("1"), try Self.exact("0"))
        #expect(SavedExample.text(try exact.saved()).contains(#""point""#))
        let changed = try exact.applying(.editLine(line.id, try Typed.tree(#"["tuple",1,2]"#)))
        #expect(!SavedExample.text(try changed.saved()).contains(#""point""#))
    }
}
