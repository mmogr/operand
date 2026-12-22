import EngineInterface
import ExpressionCore
import Operations

/// A worked example of the operation table as the worksheet would show it:
/// the operation's name, what it was asked of, and its answer. It is made
/// from the table alone, so showing it waits for no engine.
public struct WorkedExample: Hashable, Sendable {
    /// The operation's name with the example's arguments, as its badge
    /// gives it.
    public let name: String
    public let expression: ExpressionTree
    /// For an operation that puts an expression in place of a name, the two
    /// as a definition, `x := 2`, as the name alone does not say it.
    public let replacement: ExpressionTree?
    public let answer: AnswerForm

    /// The examples of `operation`, in the table's order. One that cannot
    /// be written as trees is left out; the tests hold that none is.
    public static func examples(of operation: Operation) -> [WorkedExample] {
        operation.examples.compactMap { WorkedExample($0, of: operation) }
    }

    private init?(_ example: Operation.Example, of operation: Operation) {
        let form = EngineResult.Form(example.result, isApproximate: operation.id == .approximate)
        guard let name = OperationTable.badge(of: operation.id, arguments: example.arguments),
            let expression = LineState.tree(example.input), let answer = LineState.form(form)
        else { return nil }
        self.name = name
        self.expression = expression
        self.answer = answer
        if let index = operation.parameters.firstIndex(of: .replacement), index > 0 {
            replacement = LineState.tree(.operation(.define, [example.arguments[index - 1], example.arguments[index]]))
        } else {
            replacement = nil
        }
    }
}
