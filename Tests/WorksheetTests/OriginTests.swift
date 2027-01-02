import EngineInterface
import ExpressionCore
import Operations
import TestSupport
import Testing

@testable import Worksheet

/// A line each operation of the table makes asks the engine for that
/// operation, with the arguments its badge gave, and is never worked out
/// natively, even where the native arithmetic could.
@Suite(.timeLimit(.minutes(1)))
struct OriginTests {
    @Test func everyOperationAsAnOriginAsksTheEngineForThatOperationInOrder() async throws {
        let typed = try await Worksheet().typing(#"["add",1,["div",1,2]]"#)
        let source = typed.lines[0]
        var worksheet = typed
        var requests: [EngineRequest] = []
        for operation in OperationTable.operations {
            let arguments = try operation.parameters.map { parameter in
                switch parameter {
                case .variable, .unknowns: try Typed.structure(#""x""#)
                case .significantDigits(let count), .order(let count): try Typed.structure("\(count)")
                case .replacement: try Typed.structure("2")
                }
            }
            let origin = Origin(operation: operation.id, arguments: arguments, source: source.id)
            worksheet = try worksheet.applying(
                .insertLine(
                    source.expression, origin: origin, section: typed.sections[0].id, index: worksheet.lines.count))
            requests.append(
                EngineRequest(operation: operation.id, expression: try source.expression.read(), arguments: arguments))
        }
        #expect(worksheet.lines.dropFirst().map(\.state) == requests.map { .waiting($0) })
        let engine = ScriptedEngine()
        let recalculation = Recalculation(EngineQueue(engine))
        let started = await recalculation.follow(worksheet)
        #expect(started.map(\.request) == requests)
        for asked in started { _ = await recalculation.answer(to: asked) }
        #expect(await engine.events == requests.flatMap { [.began($0), .ended($0)] })
    }
}
