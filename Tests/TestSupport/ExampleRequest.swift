import EngineInterface
import ExpressionCore
import Operations

/// A worked example of the operation table as a request, with the result
/// the engine is to give: the example's result, a decimal for approximate,
/// and checked symbolically for solve, integrate and eigenvalues, as the `Engine`
/// contract asks.
public struct ExampleRequest: Sendable {
    public let name: String
    public let request: EngineRequest
    public let result: EngineResult

    public static var all: [ExampleRequest] {
        OperationTable.operations.flatMap { operation in
            operation.examples.enumerated().map { index, example in
                let form = EngineResult.Form(example.result, isApproximate: operation.id == .approximate)
                return ExampleRequest(
                    name: "\(operation.id.rawValue), example \(index + 1)",
                    request: EngineRequest(
                        operation: operation.id, expression: example.input, arguments: example.arguments),
                    result: EngineResult(
                        form, check: [.solve, .integrate, .eigenvalues].contains(operation.id) ? .symbolic : .unchecked)
                )
            }
        }
    }
}
