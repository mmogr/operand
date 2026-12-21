import ExpressionCore
import Testing

@testable import AppUI

/// Taps select and widen, chips select a level, a tap elsewhere clears the
/// selection, and a key acts over the selection.
struct LineSelectionTests {
    /// ∫₀¹ (x+1)/2 dx, typed key by key, and the place after its first x.
    static func integral() throws -> (line: Line, afterX: Cursor) {
        let line = try LineTests.typed([
            "definite integral", "0", "next slot", "1", "next slot", "fraction", "x", "plus", "1", "next slot", "2",
            "next slot", "next slot", "x",
        ])
        let integral = try #require(line.tree.root.nodes.first)
        guard case .integral(_, let integrand, _) = integral.kind, let fraction = integrand.nodes.first else {
            throw LineSelectionError.notTyped
        }
        return (line, Cursor(slot: .slot(.numerator, template: fraction.id), offset: 1))
    }

    @Test func fourTapsOnXReachTheIntegralAndTheChipsReadTheLevels() throws {
        var (line, afterX) = try Self.integral()
        line.tap(afterX)
        #expect(line.cursor == afterX && line.selection == nil)
        var names: [String] = []
        for _ in 0..<4 {
            line.tap(afterX)
            names.append(line.path.first { $0.selection == line.selection }?.name ?? "none")
        }
        #expect(names == ["name", "numerator", "fraction", "integral"])
        #expect(line.path.map(\.name) == ["name", "numerator", "fraction", "integral"])
        #expect(line.selection == Selection(slot: .root, range: 0..<1))
        line.tap(afterX)
        #expect(line.selection == Selection(slot: .root, range: 0..<1))
    }

    @Test func aChipSelectsItsLevelAndATapElsewhereClears() throws {
        var (line, afterX) = try Self.integral()
        line.tap(afterX)
        line.tap(afterX)
        let numerator = try #require(line.path.first { $0.name == "numerator" })
        line.select(numerator)
        #expect(line.selection == numerator.selection)
        line.tap(Cursor(slot: .root, offset: 1))
        #expect(line.selection == nil && line.path.isEmpty && line.cursor == Cursor(slot: .root, offset: 1))
        line.select(numerator)
        #expect(line.selection == nil)
    }

    @Test func aKeyActsOverTheSelectionAndClearsIt() throws {
        var line = try LineTests.typed(["x", "plus", "1"])
        line.tap(Cursor(slot: .root, offset: 3))
        line.tap(Cursor(slot: .root, offset: 3))
        line.select(try #require(line.path.last))
        line.press(try LineTests.key("brackets"))
        #expect(line.selection == nil)
        guard case .brackets(let contents) = line.tree.root.nodes.first?.kind else {
            Issue.record("not wrapped")
            return
        }
        #expect(contents.nodes.count == 3 && line.tree.root.nodes.count == 1)
    }
}

enum LineSelectionError: Error {
    case notTyped
}
