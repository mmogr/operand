import EngineInterface
import ExpressionCore
import Operations
import TestSupport
import Testing

/// Every example in README.md is a worked example of the operation table, so one
/// that `SymPyEngineTests` asks the engine.
struct ReadmeExampleTests {
    @Test func everyExampleInTheReadmeIsOneTheEngineIsAsked() throws {
        let page = try #require(String(bytes: try CommittedFile.bytes("README.md"), encoding: .utf8))
        let rows = page.split(separator: "\n").map(String.init).filter { $0.hasPrefix("| `") }
        #expect(rows.count >= 5, "README.md has \(rows.count) examples")
        let asked = Set(try ExampleRequest.all.map(Self.row))
        for row in rows {
            #expect(asked.contains(row), "no worked example is this row: \(row)")
        }
    }

    /// The row an example has in the README: what is selected, its badge, and the
    /// answer.
    private static func row(_ example: ExampleRequest) throws -> String {
        let operation = try #require(OperationTable.operations.first { $0.id == example.request.operation })
        let variable = operation.parameters.first == .variable ? example.request.arguments.first : nil
        let badge = ([operation.name] + [variable].compactMap { $0.map(text) }).joined(separator: " ")
        let answer = example.result.forms.first.map { text($0.expression) } ?? ""
        return "| `\(text(example.request.expression))` | \(badge) | `\(answer)` |"
    }

    /// A structure as a line of text. One of a kind no example in the README has is
    /// named in brackets, which no row holds.
    private static func text(_ structure: Structure) -> String {
        switch structure {
        case .whole(let number): (number.isNegative ? "−" : "") + number.digits
        case .name(let name): name.text
        case .function(let name, let arguments): "\(name.text)(\(arguments.map(text).joined(separator: ", ")))"
        case .matrix(let rows):
            "[" + rows.map { "[" + $0.map(text).joined(separator: ", ") + "]" }.joined(separator: ", ") + "]"
        case .operation(let head, let parts): text(head, parts)
        default: "<\(structure)>"
        }
    }

    private static func text(_ head: Head, _ parts: [Structure]) -> String {
        switch (head, parts.count) {
        case (.add, _):
            parts.dropFirst().reduce(text(parts[0])) { sum, term in
                let term = text(term)
                return sum + (term.hasPrefix("−") ? " − " + term.dropFirst() : " + " + term)
            }
        case (.mul, _):
            parts.reduce("") { product, factor in
                if factor == .whole(WholeNumber(digits: "1", isNegative: true)!) { return product + "−" }
                if case .function = factor, !product.isEmpty { return product + " " + text(factor) }
                return product + bracketed(factor)
            }
        case (.div, 2): bracketed(parts[0]) + "/" + bracketed(parts[1])
        case (.pow, 2): bracketed(parts[0]) + raised(text(parts[1]))
        case (.equation, 2): text(parts[0]) + " = " + text(parts[1])
        case (.list, _): parts.map(text).joined(separator: ", ")
        default: "<\(head)>"
        }
    }

    private static func bracketed(_ part: Structure) -> String {
        if case .operation(.add, _) = part { "(\(text(part)))" } else { text(part) }
    }

    private static func raised(_ exponent: String) -> String {
        let digits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        return String(exponent.map { digit in digit.wholeNumberValue.map { digits[$0] } ?? "?" })
    }
}
