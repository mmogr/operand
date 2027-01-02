import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// A line typed as an inequality, a chain or a system is shown as typed, and no
/// operation is asked about one: a line an operation made that comes to say one
/// says that the operation takes none.
struct InequalityTests {
    static let heads = ["lt", "gt", "le", "ge"]
    static let chain = #"["le",["lt",["mul",-1,"a"],"x"],["decimal",25,1]]"#
    static let system = #"["system",["eq",["add","x","y"],"a"],["gt","y",["decimal",5,1]],\#(chain)]"#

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

    /// A name above has its value in one, as it has in an equation, and that is
    /// worked out by nothing. Neither says a thing beneath it, nor has a decimal
    /// to show, or defines a name for the lines below.
    @Test func aChainAndASystemAreShownAsTypedAndAskNothing() async throws {
        for typed in [Self.chain, Self.system] {
            let worksheet = try await Worksheet().typing(#"["define","a",5]"#, typed, #"["mul",2,"a"]"#)
            let line = worksheet.lines[1]
            #expect(line.state == .asTyped && line.state.sentence == nil && line.state.forms.isEmpty, "\(typed)")
            #expect(try line.expression.read() == (try Typed.structure(typed)), "\(typed)")
            #expect(worksheet.asking.isEmpty && line.decimalToAsk == nil, "\(typed)")
            #expect(worksheet.lines[2].state.sentence == nil)
            #expect(worksheet.lines[2].names.keys.map(\.text) == ["a"], "\(typed)")
        }
    }

    /// A row blank or half typed is said as any line that does not read is, and
    /// asks nothing.
    @Test func aSystemWithABlankRowSaysThatABoxIsEmptyAndAsksNothing() async throws {
        let worksheet = try await Worksheet().typing(Self.system)
        let blank = try await worksheet.changing(
            .editLine(worksheet.lines[0].id, try Typed.withABlankRow(Self.system)))
        #expect(blank.lines[0].state.sentence == "This box is empty.")
        #expect(blank.asking.isEmpty)
        #expect(try Worksheet(saved: blank.saved()).lines[0].expression == blank.lines[0].expression)
    }

    /// `f(x) = 4` alone on a line defines f where nothing does. In a row it does
    /// not, and the line below has no f.
    @Test func aRowThatStartsAsAFunctionDoesDefinesNothing() async throws {
        let held = Slot([Node(id: NodeID(3), kind: .name(Name("x")!))])
        for (sign, sentence) in [
            (NodeKind.equals, "Put × after f"), (.defines, "Nothing is defined beside a brace."),
        ] {
            let row = Slot([
                Node(id: NodeID(1), kind: .name(Name("f")!)), Node(id: NodeID(2), kind: .brackets(held)),
                Node(id: NodeID(4), kind: sign), Node(id: NodeID(5), kind: .digit(Digit(4)!)),
            ])
            let system = Node(id: NodeID(99), kind: .system(SystemRows([row, Slot()])!))
            let blank = Worksheet()
            let worksheet = try await blank.changing(
                .insertLine(
                    try ExpressionTree(root: Slot([system])), origin: nil, section: blank.sections[0].id, index: 0)
            ).typing("1")
            #expect(worksheet.lines[0].state.sentence?.hasPrefix(sentence) == true, "\(sentence)")
            #expect(worksheet.lines[0].expression.root.nodes[0].kind == system.kind)
            #expect(worksheet.lines[1].names.isEmpty)
        }
    }

    /// The operations are the table's, so one added to it is held to this. A system with an
    /// inequality in it is refused by Solve for that, and by the others as a system.
    @Test func everyOperationRefusesAnInequalityAChainAndASystemWithOneAndAsksNothing() async throws {
        let ten = try Typed.structure("10")
        let variable = try Typed.structure(#""x""#)
        for operation in OperationTable.operations {
            let arguments = operation.parameters.map { parameter in
                switch parameter {
                case .variable, .unknowns: variable
                case .significantDigits, .order, .replacement: ten
                }
            }
            let inequalities = Self.heads.map { (#"["\#($0)","x",2]"#, LineError.takesNoInequality, "an inequality") }
            let takesSystems = operation.id == .solve
            let ofASystem = takesSystems ? LineError.takesNoInequality : .takesNoSystem
            for (expression, refusal, kind) in inequalities + [
                (Self.chain, .takesNoInequality, "an inequality"),
                (Self.system, ofASystem, takesSystems ? "an inequality" : "a system"),
            ] {
                let typed = try await Worksheet().typing(#"["add",["pow","x",2],-1]"#)
                let source = typed.lines[0]
                let made = try typed.applying(
                    .insertLine(
                        source.expression,
                        origin: Origin(operation: operation.id, arguments: arguments, source: source.id),
                        section: typed.sections[0].id, index: 1))
                #expect(made.asking.map(\.request.operation).contains(operation.id))
                let edited = try made.applying(
                    .editLine(made.lines[1].id, try Typed.tree(expression)))
                #expect(edited.lines[1].state == .refused(refusal), "\(operation.id) \(expression)")
                #expect(edited.lines[1].state.sentence == "This cannot be done to \(kind).")
                #expect(!edited.asking.map(\.line).contains(made.lines[1].id))
            }
        }
    }
}
