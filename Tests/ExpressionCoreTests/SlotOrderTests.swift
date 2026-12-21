import Testing

@testable import ExpressionCore

/// Each kind lists its slots in the order a person reads them, and a slot
/// left out is not listed.
struct SlotOrderTests {
    @Test func eachTemplateListsItsSlotsInReadingOrder() throws {
        let expected: [(notation: String, roles: [SlotRole])] = [
            ("@frac(;)", [.numerator, .denominator]),
            ("@pow(;)", [.base, .exponent]),
            ("@sqrt()", [.radicand]),
            ("@root(;)", [.index, .radicand]),
            ("@sin()", [.argument]),
            ("@abs()", [.contents]),
            ("@br()", [.contents]),
            ("@int(;;;)", [.lowerLimit, .upperLimit, .integrand, .variable]),
            ("@int(;)", [.integrand, .variable]),
            ("@sum(;;;)", [.variable, .lowerLimit, .upperLimit, .body]),
            ("@prod(;;;)", [.variable, .lowerLimit, .upperLimit, .body]),
            ("@lim(;;)", [.variable, .target, .body]),
            ("@diff(;)", [.variable, .body]),
        ]
        for (notation, roles) in expected {
            let template = try #require(try TreeNotation.tree(notation).root.nodes.first)
            #expect(template.kind.slots.map(\.role) == roles, "\(notation)")
        }
    }

    @Test func whatIsTypedInARowHasNoSlots() throws {
        let row = try TreeNotation.tree("7.x+-*/=:=")
        #expect(row.root.nodes.count == 9)
        #expect(row.root.nodes.allSatisfy { $0.kind.slots.isEmpty })
    }
}
