import Testing

@testable import ExpressionCore

struct EmptyLineTests {
    @Test func theEmptyLineIsWellFormedAndHoldsOnePlace() {
        #expect(ExpressionTree.empty.malformation == nil)
        #expect(ExpressionTree.empty.places == [Cursor(slot: .root, offset: 0)])
    }
}
