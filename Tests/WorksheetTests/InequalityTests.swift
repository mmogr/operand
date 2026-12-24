import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// A line typed as an inequality is shown as typed, and no operation is
/// asked about one: a line an operation made that comes to say one says that
/// the operation takes none.
struct InequalityTests {
    static let heads = ["lt", "gt", "le", "ge"]

    @Test func anInequalityIsShownAsTypedAndAsksNothing() async throws {
        for head in Self.heads {
            let worksheet = try await Worksheet().typing(
                #"["define","a",5]"#, #"["\#(head)","y",["add","a","x"]]"#, #"["mul",2,"a"]"#)
            let line = worksheet.lines[1]
            #expect(line.state == .asTyped && line.state.sentence == nil, "\(head)")
            #expect(try line.expression.read() == (try Typed.structure(#"["\#(head)","y",["add","a","x"]]"#)))
            #expect(worksheet.asking.isEmpty)
            #expect(worksheet.lines[2].state.sentence == nil)
        }
    }

    /// The operations are the table's, so one added to it is held to this.
    @Test func everyOperationRefusesAnInequalityAndAsksNothing() async throws {
        let ten = try Typed.structure("10")
        let variable = try Typed.structure(#""x""#)
        for operation in OperationTable.operations {
            let arguments = operation.parameters.map { parameter in
                switch parameter {
                case .variable: variable
                case .significantDigits, .order, .replacement: ten
                }
            }
            for head in Self.heads {
                let typed = try await Worksheet().typing(#"["add",["pow","x",2],-1]"#)
                let source = typed.lines[0]
                let made = try typed.applying(
                    .insertLine(
                        source.expression,
                        origin: Origin(operation: operation.id, arguments: arguments, source: source.id),
                        section: typed.sections[0].id, index: 1))
                #expect(made.asking.map(\.request.operation).contains(operation.id))
                let edited = try made.applying(
                    .editLine(made.lines[1].id, try Typed.tree(#"["\#(head)","x",2]"#)))
                #expect(edited.lines[1].state == .refused(.takesNoInequality), "\(operation.id) \(head)")
                #expect(edited.lines[1].state.sentence == "This operation takes no inequality.")
                #expect(!edited.asking.map(\.line).contains(made.lines[1].id))
            }
        }
    }
}
