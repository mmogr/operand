import Testing

@testable import Operations

/// What a line an operation made is called: the text of the badge that made
/// it, worked out again from the operation and its arguments.
struct BadgeTextTests {
    @Test func anOperationWithItsArgumentsIsCalledWhatItsBadgeSays() throws {
        #expect(OperationTable.badge(of: .factor, arguments: []) == "Factor")
        let name = try Spelt.structure(#""x""#)
        #expect(OperationTable.badge(of: .differentiate, arguments: [name]) == "Differentiate by x")
        for expression in [#"["mul","b",["sin","a"]]"#, #"["eq",["add","x","y"],3]"#, #"["div",1,3]"#] {
            let offers = OperationTable.offers(for: try #require(try Spelt.line(expression)))
            #expect(!offers.isEmpty)
            for offer in offers {
                #expect(OperationTable.badge(of: offer.operation, arguments: offer.arguments) == offer.badge)
            }
        }
    }
}
