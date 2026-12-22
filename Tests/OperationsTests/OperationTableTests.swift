import ExpressionCore
import Testing

@testable import Operations

/// The operation table: the operations it holds, and a worked example for
/// each that can be typed, is offered on its own input unless the operation
/// takes a replacement, and can be shown.
struct OperationTableTests {
    @Test func theTableHoldsTheFirstOperationsEachOnceInOrder() {
        #expect(
            OperationTable.operations.map(\.id) == [
                .simplify, .expand, .factor, .partialFractions, .solve, .differentiate, .integrate, .limit, .sum,
                .product, .series, .substitute, .approximate, .determinant, .inverse, .transpose, .eigenvalues,
                .rowReduce,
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

    /// No selection gives a replacement, so an operation that takes one is
    /// not offered, even on its own example's input.
    @Test func eachExampleIsOfferedOnItsOwnInputWithAllItsArgumentsButAReplacement() throws {
        for operation in OperationTable.operations {
            // A replacement, the last argument, is asked for once the badge is tapped.
            let asked = operation.parameters.contains(.replacement) ? 1 : 0
            #expect(!operation.parameters.dropLast().contains(.replacement), "\(operation.id)")
            for example in operation.examples {
                let level = try Spelt.line(example.input)
                let line = try #require(level, "\(operation.id)")
                #expect(line.meaning == example.input, "\(operation.id)")
                let offered = OperationTable.offers(for: line).map { ($0.operation, $0.arguments) }
                #expect(
                    offered.contains { $0 == operation.id && $1 == example.arguments.dropLast(asked) },
                    "\(operation.id)")
            }
        }
        #expect(OperationTable.operations.contains { $0.parameters.contains(.replacement) })
    }

    /// A result that is a list, as solve's roots are, is written item by
    /// item, as a tree holds no list.
    @Test func eachExamplesInputAndResultAreWrittenAsTreesThatReadBack() throws {
        for operation in OperationTable.operations {
            for example in operation.examples {
                let items: [Structure] =
                    if case .operation(.list, let items) = example.result { items } else { [example.result] }
                for structure in [example.input] + items {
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
