import Testing

@testable import ExpressionCore

/// A drag selects the run between its ends, reaching round a template it
/// starts or ends inside, and a place is held by a selection from its
/// start to its end and anywhere inside a template it holds.
struct SelectionSpanTests {
    /// The run a drag from the place `start` marks to the place `end`
    /// marks selects, in the same tree, marked `{` and `}`.
    private func span(_ start: String, _ end: String) throws -> String? {
        let (tree, first) = try TreeNotation.place(start)
        let (other, last) = try TreeNotation.place(end)
        #expect(tree == other)
        return tree.span(from: first, to: last).map { TreeNotation.text(tree, selection: $0) }
    }

    @Test func aDragInOneRowSelectsTheRunBetweenItsEndsWhicheverWayItGoes() throws {
        #expect(try span("|1+2+3", "1+2|+3") == "{1+2}+3")
        #expect(try span("1+2|+3", "|1+2+3") == "{1+2}+3")
        #expect(try span("1+@frac(x|+1;2)", "1+@frac(x+1|;2)") == "1+@frac(x{+1};2)")
    }

    @Test func aDragThatSpansNothingSelectsNothing() throws {
        #expect(try span("1+|2", "1+|2") == nil)
    }

    @Test func aDragFromInsideATemplateReachesRoundIt() throws {
        #expect(try span("1+@frac(x|;2)+3", "1+@frac(x;2)+3|") == "1+{@frac(x;2)+3}")
        #expect(try span("@frac(x|;2)", "@frac(x;2|)") == "{@frac(x;2)}")
        #expect(try span("@int(0;1;@frac(x|+1;2);x)", "@int(0;1;@frac(x+1;2);x|)") == "{@int(0;1;@frac(x+1;2);x)}")
    }

    @Test func aPlaceIsHeldFromTheStartToTheEndOfASelectionAndInsideItsTemplates() throws {
        let (tree, start) = try TreeNotation.place("1|+@frac(x;2)+3")
        let (_, end) = try TreeNotation.place("1+@frac(x;2)|+3")
        let selection = try #require(tree.span(from: start, to: end))
        #expect(TreeNotation.text(tree, selection: selection) == "1{+@frac(x;2)}+3")
        let held = ["1|+@frac(x;2)+3", "1+@frac(x|;2)+3", "1+@frac(x;2|)+3", "1+@frac(x;2)|+3"]
        let outside = ["|1+@frac(x;2)+3", "1+@frac(x;2)+|3", "1+@frac(x;2)+3|"]
        for text in held { #expect(tree.holds(selection, try TreeNotation.place(text).cursor), "\(text)") }
        for text in outside { #expect(!tree.holds(selection, try TreeNotation.place(text).cursor), "\(text)") }
    }
}
