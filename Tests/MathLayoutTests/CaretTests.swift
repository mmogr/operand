import ExpressionCore
import MathLayout
import Testing

/// Every cursor place has a caret in its slot, and two places at one spot
/// are drawn a band apart.
struct CaretTests {
    /// A caret's line, as a test expects it.
    struct Line {
        let across: Double
        let top: Double
        let bottom: Double
    }

    static func caret(_ across: Double, _ top: Double, _ bottom: Double) -> Line {
        Line(across: across, top: top, bottom: bottom)
    }

    static func near(_ found: Caret?, _ expected: Line) -> Bool {
        guard let found else { return false }
        return MathLayoutTests.near(found.across, expected.across) && MathLayoutTests.near(found.top, expected.top)
            && MathLayoutTests.near(found.bottom, expected.bottom)
    }

    @Test func thePlaceBeforeAPowerAndBeforeItsBaseAreABandApart() throws {
        let trees = Trees()
        let square = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
        let layout = Layout(try Trees.tree([square]), metrics: TestFont.metrics)
        let base = SlotReference.slot(.base, template: square.id)
        let exponent = SlotReference.slot(.exponent, template: square.id)
        let expected: [(Cursor, Line)] = [
            (Cursor(slot: .root, offset: 0), Self.caret(0, 0, 0.9375)),
            (Cursor(slot: base, offset: 0), Self.caret(0.05, 0.4375, 0.9375)),
            (Cursor(slot: base, offset: 1), Self.caret(0.5, 0.4375, 0.9375)),
            (Cursor(slot: exponent, offset: 0), Self.caret(0.5, 0, 0.5625)),
            (Cursor(slot: exponent, offset: 1), Self.caret(0.875, 0, 0.5625)),
            (Cursor(slot: .root, offset: 1), Self.caret(0.9375, 0, 0.9375)),
        ]
        for (cursor, caret) in expected {
            #expect(Self.near(layout.caret(at: cursor), caret), "\(cursor)")
        }
    }

    @Test func thePlaceAfterASumAndAfterItsBodyAreABandApart() throws {
        let trees = Trees()
        let sum = trees.node(
            .sum(variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"), body: trees.row("k"))
        )
        let layout = Layout(try Trees.tree([sum]), metrics: TestFont.metrics)
        let end = 1.5 + 3.0 / 18 + 0.5
        let body = SlotReference.slot(.body, template: sum.id)
        #expect(Self.near(layout.caret(at: Cursor(slot: .root, offset: 1)), Self.caret(end, 0, 2.8125)))
        #expect(Self.near(layout.caret(at: Cursor(slot: body, offset: 1)), Self.caret(end - 0.05, 1.125, 1.625)))
        #expect(Self.near(layout.caret(at: Cursor(slot: body, offset: 0)), Self.caret(end - 0.5, 1.125, 1.625)))
        let upper = SlotReference.slot(.upperLimit, template: sum.id)
        #expect(Self.near(layout.caret(at: Cursor(slot: upper, offset: 0)), Self.caret(0.5625, 0, 0.375)))
    }

    @Test func aPlaceBetweenTwoNodesIsMidwayAndAnEmptySlotsIsInItsMiddle() throws {
        let trees = Trees()
        let sum = trees.row("1+x")
        let empty = trees.node(.fraction(numerator: Slot(), denominator: trees.row("2")))
        let layout = Layout(try ExpressionTree(root: Slot(sum.nodes + [empty])), metrics: TestFont.metrics)
        let medium = 4.0 / 18
        #expect(Self.near(layout.caret(at: Cursor(slot: .root, offset: 1)), Self.caret(0.5 + medium / 2, 0, 1.78125)))
        let numerator = layout.frame(of: .slot(.numerator, template: empty.id))
        let caret = layout.caret(at: Cursor(slot: .slot(.numerator, template: empty.id), offset: 0))
        #expect(numerator.map { MathLayoutTests.near($0.left + $0.width / 2, caret?.across ?? 0) } == true)
    }

    @Test func everyPlaceHasACaretInItsSlotAndNoOtherCursorHasOne() throws {
        for (tree, layout) in try LayoutPropertyTests.layouts() {
            for place in tree.places {
                let caret = layout.caret(at: place)
                let slot = layout.frame(of: place.slot)
                #expect(caret != nil && slot != nil)
                if let caret, let slot {
                    #expect(caret.across >= slot.left - 1e-9 && caret.across <= slot.right + 1e-9)
                    #expect(caret.top == slot.top && caret.bottom == slot.bottom)
                }
            }
            let past = tree.root.nodes.count + 1
            #expect(layout.caret(at: Cursor(slot: .root, offset: past)) == nil)
        }
    }
}
