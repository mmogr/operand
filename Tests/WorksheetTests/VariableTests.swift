import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// `:=` gives a name a value for the lines below it in its section, once.
struct VariableTests {
    @Test func aDefinitionGivesItsNameAValueForTheLinesBelowIt() async throws {
        let worksheet = try await Worksheet().typing(#"["define","x",["div",1,2]]"#, #"["add","x",1]"#)
        #expect(worksheet.lines[0].state == (try Self.number(#"["div",1,2]"#)))
        #expect(worksheet.lines[1].state == (try Self.number(#"["add",["div",1,2],1]"#)))
    }

    @Test func aUseAboveTheDefinitionAndANameWithNoDefinitionAreLeftSymbolic() async throws {
        let worksheet = try await Worksheet().typing(#"["add","x",1]"#, #"["define","x",2]"#, #"["mul","y","x"]"#)
        #expect(worksheet.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
        #expect(worksheet.lines[2].state == .waiting(try WorksheetModelTests.simplify(#"["mul","y",2]"#)))
    }

    @Test func aSecondDefinitionInASectionIsAnErrorOnItsLineAndTheFirstStands() async throws {
        let worksheet = try await Worksheet().typing(#"["define","x",1]"#, #"["define","x",2]"#, #"["add","x",1]"#)
        #expect(worksheet.lines[1].state == .refused(.definedTwice(try Self.name("x"))))
        #expect(worksheet.lines[1].state.sentence == "The name x is defined already in this section.")
        #expect(worksheet.lines[2].state == (try Self.number(#"["add",1,1]"#)))
    }

    @Test func onceTheFirstDefinitionIsRemovedTheSecondStands() async throws {
        let worksheet = try await Worksheet().typing(#"["define","x",1]"#, #"["define","x",2]"#, #"["add","x",1]"#)
        let removed = try await worksheet.changing(.removeLine(worksheet.lines[0].id))
        #expect(removed.lines[0].state == (try Self.number("2")))
        #expect(removed.lines[1].state == (try Self.number(#"["add",2,1]"#)))
        let gone = try await removed.changing(.removeLine(removed.lines[0].id))
        #expect(gone.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
    }

    @Test func aNewSectionStartsWithNoNames() async throws {
        let worksheet = try await Worksheet().typing(#"["define","x",1]"#).changing(.insertSection(title: "", index: 1))
            .typing(#"["add","x",1]"#, #"["define","x",5]"#, #"["add","x",1]"#)
        #expect(worksheet.lines[1].state == .waiting(try WorksheetModelTests.simplify(#"["add","x",1]"#)))
        #expect(worksheet.lines[2].state == (try Self.number("5")))
        #expect(worksheet.lines[3].state == (try Self.number(#"["add",5,1]"#)))
    }

    @Test func aChangeToADefinitionReachesEveryLineThatUsesItThroughOthers() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",1]"#, #"["define","y",["add","x",1]]"#, #"["mul","y",2]"#)
        #expect(worksheet.lines[2].state == (try Self.number(#"["mul",2,2]"#)))
        let edited = try await worksheet.changing(
            .editLine(worksheet.lines[0].id, try Typed.tree(#"["define","x",3]"#)))
        #expect(
            edited.lines.map(\.state) == [
                try Self.number("3"), try Self.number(#"["add",3,1]"#), try Self.number(#"["mul",4,2]"#),
            ])
    }

    @Test func aDefinitionInTermsOfItselfIsRefusedAndTheLinesThatUseItSaySo() async throws {
        let direct = try await Worksheet().typing(#"["define","x",["add","x",1]]"#, #"["mul","x",2]"#)
        #expect(direct.lines[0].state == .refused(.definesItself(try Self.name("x"))))
        #expect(direct.lines[0].state.sentence == "The name x is defined in terms of itself.")
        #expect(direct.lines[1].state == .refused(.inputFailed(try Self.name("x"))))
        let through = try await Worksheet().typing(
            #"["define","a",["add","b",1]]"#, #"["define","c",["mul","a",2]]"#, #"["define","b","c"]"#)
        #expect(through.lines[2].state == .refused(.definesItself(try Self.name("b"))))
    }

    @Test func aLineWhoseInputFailedSaysWhichAndShowsNoValue() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",["div",1,0]]"#, #"["define","y",["add","x",1]]"#, #"["add","y",1]"#)
        #expect(worksheet.lines[0].state.sentence == "This divides by zero.")
        #expect(worksheet.lines[1].state == .refused(.inputFailed(try Self.name("x"))))
        #expect(worksheet.lines[2].state == .refused(.inputFailed(try Self.name("y"))))
        #expect(worksheet.lines[2].state.sentence == "The line that defines y has no value.")
    }

    @Test func aLineThatUsesADefinitionWithNoValueYetWaitsForIt() async throws {
        let worksheet = try await Worksheet().typing(#"["define","x",["sqrt",2]]"#, #"["add","x",1]"#)
        #expect(worksheet.lines[0].state == .waiting(try WorksheetModelTests.simplify(#"["sqrt",2]"#)))
        #expect(worksheet.lines[1].state == .waitingForInput(try Self.name("x")))
        #expect(worksheet.lines[1].state.sentence == nil)
    }

    @Test func aTemplatesOwnVariableIsNotGivenTheValueButItsLimitsAre() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",3]"#, #"["sum","x","x",1,3]"#, #"["sum","k","k",1,"x"]"#,
            #"["integral","x","x",0,"x"]"#, #"["limit","x","x","x"]"#)
        let sent = worksheet.lines.dropFirst().map(\.state)
        #expect(
            sent == [
                .waiting(try WorksheetModelTests.simplify(#"["sum","x","x",1,3]"#)),
                .waiting(try WorksheetModelTests.simplify(#"["sum","k","k",1,3]"#)),
                .waiting(try WorksheetModelTests.simplify(#"["integral","x","x",0,3]"#)),
                .waiting(try WorksheetModelTests.simplify(#"["limit","x","x",3]"#)),
            ])
    }

    @Test func aValueATemplateWouldCaptureIsRefused() async throws {
        let worksheet = try await Worksheet().typing(#"["define","t",2]"#, #"["define","y",["mul","t",1]]"#)
        #expect(worksheet.lines[1].state == (try Self.number(#"["mul",2,1]"#)))
        let captured = try await Worksheet().typing(
            #"["define","y","t"]"#, #"["sum","y","t",1,3]"#, #"["sum","y","k",1,3]"#)
        #expect(captured.lines[0].state == .asTyped)
        #expect(captured.lines[1].state == .refused(.captured(try Self.name("y"), variable: try Self.name("t"))))
        #expect(
            captured.lines[1].state.sentence
                == "The value of y holds t, which a template here takes as its own variable.")
        #expect(captured.lines[2].state == .waiting(try WorksheetModelTests.simplify(#"["sum","t","k",1,3]"#)))
    }

    @Test func aValueThatHoldsANameDefinedOnlyBelowItIsRefusedWhereItIsUsed() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","a","b"]"#, #"["define","b",2]"#, #"["add","a","b"]"#, #"["mul","a",3]"#, #""b""#)
        let refused = LineState.refused(.definedBelow(try Self.name("a"), uses: try Self.name("b")))
        #expect(worksheet.lines[2].state == refused && worksheet.lines[3].state == refused)
        #expect(worksheet.lines[2].state.sentence == "The value of a holds b, which is defined only below a.")
        #expect(worksheet.lines[4].state == (try Self.number("2")))
        let cycle = try await Worksheet().typing(#"["define","a","b"]"#, #"["define","b",["add","a",1]]"#)
        #expect(cycle.lines[1].state == .refused(.definesItself(try Self.name("b"))))
    }

    @Test func aDefinedNameIsRefusedAsTheVariableOfADerivativeAnIntegralOrAnOperation() async throws {
        let typed = try await Worksheet().typing(
            #"["define","x",3]"#, #"["derivative",["pow","x",2],"x"]"#, #"["integral","x","x"]"#,
            #"["derivative",["mul","x","t"],"t"]"#)
        #expect(typed.lines[1].state == .refused(.variableIsDefined(try Self.name("x"))))
        #expect(typed.lines[2].state == .refused(.variableIsDefined(try Self.name("x"))))
        #expect(
            typed.lines[3].state == .waiting(try WorksheetModelTests.simplify(#"["derivative",["mul",3,"t"],"t"]"#)))
        let origin = Origin(
            operation: .differentiate, arguments: [try Typed.structure(#""x""#)], source: typed.lines[0].id)
        let made = try await typed.changing(
            .insertLine(try Typed.tree(#"["pow","x",2]"#), origin: origin, section: typed.sections[0].id, index: 4))
        #expect(made.lines[4].state == .refused(.variableIsDefined(try Self.name("x"))))
        #expect(
            made.lines[4].state.sentence == "The name x has a value in this section, so it cannot be a variable here.")
    }

    @Test func aFunctionsDefinitionIsRefusedAndDefinesNothing() async throws {
        let worksheet = try await Worksheet().typing(#"["define",["f","x"],["pow","x",2]]"#, #"["define","f",2]"#)
        #expect(worksheet.lines[0].state == .refused(.functionDefinition))
        #expect(worksheet.lines[0].state.sentence == "A function cannot be defined yet.")
        #expect(worksheet.lines[1].state == (try Self.number("2")))
    }

    @Test func aValueThatWouldTakeALinePastTheBoundsIsRefused() async throws {
        // x ÷ 2 ÷ 2 … reads with x 128 levels deep, the deepest a structure is.
        var nodes = [Node(id: NodeID(1), kind: .name(try Self.name("x")))]
        for index in 0..<127 {
            nodes += [
                Node(id: NodeID(2 * index + 2), kind: .divide),
                Node(id: NodeID(2 * index + 3), kind: .digit(Digit(2)!)),
            ]
        }
        let deep = try ExpressionTree(root: Slot(nodes))
        let section = Worksheet().sections[0].id
        let worksheet = try await Worksheet().typing(#"["define","x",["div",1,3]]"#)
            .changing(.insertLine(deep, origin: nil, section: section, index: 1))
        #expect(worksheet.lines[1].state == .refused(.tooLarge))
        let large = Structure.operation(.add, Array(repeating: .whole(WholeNumber(digits: "1")!), count: 15_000))
        var wide = Substitution(values: [try Self.name("a"): .init(large)], defined: [try Self.name("a")])
        #expect(throws: LineError.tooLarge) { try wide.apply(to: try Typed.structure(#"["add","a","a"]"#)) }
    }

    static func name(_ text: String) throws -> Name { try #require(Name(text)) }

    /// The state of a line typed that asks about `expression`, with its
    /// names replaced, and is answered with the number it works out to.
    static func number(_ expression: String) throws -> LineState {
        .answered(.number(try Typed.number(expression)), for: try WorksheetModelTests.simplify(expression))
    }
}
