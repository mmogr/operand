import ExpressionCore
import Testing

@testable import Operations

/// The operation table: the operations it starts with, and a worked example
/// for each that can be typed, is offered on its own input, and can be
/// shown.
struct OperationTableTests {
    @Test func theTableHoldsTheFirstOperationsEachOnceInOrder() {
        #expect(
            OperationTable.operations.map(\.id) == [
                .simplify, .expand, .factor, .solve, .differentiate, .integrate, .approximate,
            ])
        #expect(OperationTable.operations.map(\.id) == OperationID.allCases)
        #expect(OperationTable.operations.map(\.id.rawValue) == OperationID.allCases.map(\.rawValue))
    }

    @Test func everyOperationHasAWorkedExample() {
        for operation in OperationTable.operations {
            #expect(!operation.examples.isEmpty, "\(operation.id) has no example")
        }
    }

    @Test func eachExampleHasAnArgumentForEachParameter() {
        for operation in OperationTable.operations {
            for example in operation.examples {
                #expect(example.arguments.count == operation.parameters.count, "\(operation.id)")
            }
        }
    }

    @Test func eachExampleIsOfferedOnItsOwnInput() throws {
        for operation in OperationTable.operations {
            for example in operation.examples {
                let level = try Spelt.line(example.input)
                let line = try #require(level, "\(operation.id)")
                #expect(line.meaning == example.input, "\(operation.id)")
                let offered = OperationTable.offers(for: line).map { ($0.operation, $0.arguments) }
                #expect(offered.contains { $0 == operation.id && $1 == example.arguments }, "\(operation.id)")
            }
        }
    }

    @Test func eachExamplesInputAndResultAreWrittenAsTreesThatReadBack() throws {
        for operation in OperationTable.operations {
            for example in operation.examples {
                for structure in [example.input, example.result] {
                    let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
                    #expect(try tree.read() == structure, "\(operation.id)")
                }
            }
        }
    }

    @Test func eachExampleEncodesAndDecodesUnchanged() throws {
        for operation in OperationTable.operations {
            for example in operation.examples {
                for structure in [example.input, example.result] + example.arguments {
                    #expect(try Structure(encoded: try structure.encoded()) == structure, "\(operation.id)")
                }
            }
        }
    }
}
