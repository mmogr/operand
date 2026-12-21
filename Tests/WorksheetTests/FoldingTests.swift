import Testing

@testable import Worksheet

/// A section folds and unfolds, the section of a line the keypad edits is
/// unfolded, and every section has a divider but a lone untitled first one.
struct FoldingTests {
    @Test func aSectionFoldsAndUnfoldsAndRevealingALineUnfoldsItsSection() async throws {
        let typed = try await Worksheet().typing("1").applying(.insertSection(title: "B", index: 1)).typing("2")
        let (first, second) = (typed.sections[0].id, typed.sections[1].id)
        var folding = Folding()
        folding.toggle(second)
        #expect(folding.isFolded(second) && !folding.isFolded(first))
        folding.reveal(typed.lines[0].id, in: typed)
        #expect(folding.isFolded(second))
        folding.reveal(typed.lines[1].id, in: typed)
        #expect(!folding.isFolded(second))
        folding.toggle(first)
        folding.toggle(first)
        folding.reveal(LineID(99), in: typed)
        #expect(folding == Folding())
    }

    @Test func everySectionHasADividerButALoneUntitledFirstOne() throws {
        let lone = Worksheet()
        #expect(!lone.hasDivider(lone.sections[0].id))
        let titled = try lone.applying(.retitleSection(lone.sections[0].id, title: "Forces"))
        #expect(titled.hasDivider(titled.sections[0].id))
        let two = try lone.applying(.insertSection(title: "", index: 1))
        #expect(two.sections.allSatisfy { two.hasDivider($0.id) })
        #expect(!two.hasDivider(SectionID(99)))
    }
}
