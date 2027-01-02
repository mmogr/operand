import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// Each worked example of the operation table as the worksheet shows it, with a power of e
/// as its key types it.
struct WorkedExampleTests {
    private static func operation(_ id: OperationID) throws -> Operation {
        try #require(OperationTable.operations.first { $0.id == id })
    }

    /// What an answer of one case with one solution says, as a system of what it gives.
    private static func meaning(of cases: CasesForm) throws -> Structure? {
        guard cases.shown.count == 1, cases.others.isEmpty, !cases.leavesSomeOut,
            case .solutions(let solutions) = cases.shown[0].content, solutions.count == 1
        else { return nil }
        return .operation(
            .system,
            try solutions[0].parts.flatMap(\.pieces).map { piece in
                guard case .maths(let tree) = piece else { throw EngineError.cancelled }
                return try tree.read()
            })
    }

    @Test func everyExampleOfTheTableIsShownWithItsInputAndItsResult() throws {
        for operation in OperationTable.operations {
            let shown = WorkedExample.examples(of: operation)
            #expect(shown.count == operation.examples.count, "\(operation.id)")
            for (example, line) in zip(operation.examples, shown) {
                #expect(line.name.hasPrefix(operation.name), "\(operation.id)")
                #expect(try line.expression.read() == example.input.withPowersOfE, "\(operation.id)")
                #expect((line.replacement != nil) == operation.parameters.contains(.replacement), "\(operation.id)")
                switch line.answer.content {
                case .maths(let tree): #expect(try tree.read() == example.result, "\(operation.id)")
                case .list(let trees):
                    #expect(try .operation(.list, trees.map { try $0.read() }) == example.result, "\(operation.id)")
                case .cases(let cases):
                    #expect(try Self.meaning(of: cases) == example.result, "\(operation.id)")
                case .solutions: Issue.record("\(operation.id) has a rounded solution")
                case .text: #expect(line.answer.isApproximate, "\(operation.id)")
                }
            }
        }
    }

    @Test func piIsApproximatedToTheBadgesTenDigits() throws {
        let example = try #require(WorkedExample.examples(of: try Self.operation(.approximate)).first)
        #expect(example.answer == AnswerForm(content: .text("3.141592654"), isApproximate: true))
    }

    @Test func substituteShowsWhatIsPutInPlaceOfTheName() throws {
        let example = try #require(WorkedExample.examples(of: try Self.operation(.substitute)).first)
        #expect(example.name == "Substitute for x")
        #expect(try example.replacement?.read() == (try Typed.structure(#"["eq","x",2]"#)))
    }
}
