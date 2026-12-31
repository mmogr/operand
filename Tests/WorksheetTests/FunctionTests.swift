import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// `f(x) := x²` gives the lines below it in its section a function to call,
/// and a name defined as a value multiplies the brackets after it. Each
/// line is typed key by key (`Keyed`).
struct FunctionTests {
    /// The state of the last of `lines`.
    static func last(_ lines: String...) async throws -> LineState {
        var worksheet = Worksheet()
        for line in lines { worksheet = try await worksheet.keying(line) }
        return try #require(worksheet.lines.last).state
    }

    /// The number the last of `lines` is worked out to, natively.
    static func value(_ lines: String...) async throws -> Fraction? {
        var worksheet = Worksheet()
        for line in lines { worksheet = try await worksheet.keying(line) }
        return value(of: try #require(worksheet.lines.last).state)
    }

    static func value(of state: LineState) -> Fraction? {
        if case .answered(.number(let number), _) = state { number } else { nil }
    }

    static func waiting(_ expression: String) throws -> LineState {
        .waiting(try WorksheetModelTests.simplify(expression))
    }

    static func unreadable(_ state: LineState) -> ReadingRefusal.Reason? {
        if case .refused(.unreadable(let refusal)) = state { refusal.reason } else { nil }
    }

    @Test func aDefinedFunctionIsCalledOnTheLinesBelow() async throws {
        let square = "f(x):x^2"
        let worksheet = try await Worksheet().keying(square, "f(2)")
        #expect(worksheet.lines[0].state == .asTyped && worksheet.lines[0].state.sentence == nil)
        #expect(worksheet.lines[1].state == (try VariableTests.number(#"["pow",2,2]"#)))
        #expect(try await Self.last(square, "f(a+1)") == (try Self.waiting(#"["pow",["add","a",1],2]"#)))
        #expect(try await Self.value(square, "f(f(2))") == (try Typed.number(#"["pow",["pow",2,2],2]"#)))
        #expect(try await Self.value(square, "a:3", "f(a)") == (try Typed.number(#"["pow",3,2]"#)))
        #expect(try await Self.value(square, "f(0-2)") == (try Typed.number(#"["pow",["add",0,-2],2]"#)))
        #expect(try await Self.value("f(x,y):x-y", "f(5,2)") == (try Typed.number(#"["add",5,["mul",-1,2]]"#)))
    }

    @Test func aCallIsOneOperandWhateverStandsAroundIt() async throws {
        let double = "f(x):x+1"
        #expect(try await Self.value(double, "f(2)^2") == (try Typed.number("9")))
        #expect(try await Self.value(double, "2f(3)") == (try Typed.number("8")))
        #expect(try await Self.last(double, "f(2)!") == (try Self.waiting(#"["factorial",["add",2,1]]"#)))
        #expect(try await Self.value(double, "f(2)f(3)") == (try Typed.number("12")))
        #expect(try await Self.value(double, "6/f(2)") == (try Typed.number("2")))
        #expect(try await Self.value(double, "-f(2)^2") == (try Typed.number("-9")))
        #expect(try await Self.value(double, "1-f(2)") == (try Typed.number("-2")))
    }

    @Test func aNameDefinedAsAValueMultipliesTheBracketsAfterIt() async throws {
        #expect(try await Self.value("a:3", "b:4", "a(b+1)") == (try Typed.number("15")))
        #expect(try await Self.value("a:3", "a(2)(5)") == (try Typed.number("30")))
        #expect(try await Self.value("a:3", "-a(2)") == (try Typed.number("-6")))
        #expect(try await Self.value("a:3", "a(2)^2") == (try Typed.number("12")))
        #expect(try await Self.last("a:3", "a(b+1)") == (try Self.waiting(#"["mul",3,["add","b",1]]"#)))
        #expect(Self.unreadable(try await Self.last("a:3", "a(1,2)")) == .valueBeforeArguments)
    }

    @Test func aParameterOrATemplatesVariableMultipliesTheBracketsAfterIt() async throws {
        let sum = #"["sum",["mul","x",2],"x",1,3]"#
        #expect(try await Self.value("f(x):x(x+1)", "f(2)") == (try Typed.number("6")))
        #expect(try await Self.value("f(x):x(x+1)^2", "f(2)") == (try Typed.number("18")))
        #expect(try await Self.value("x:5", "f(x):x(x+1)", "f(2)") == (try Typed.number("6")))
        #expect(try await Self.last("Σx>1>3>x(2)") == (try Self.waiting(sum)))
        #expect(try await Self.last("x:5", "Σx>1>3>x(2)>+x(3)") == (try Self.waiting(#"["add",\#(sum),["mul",5,3]]"#)))
        #expect(Self.unreadable(try await Self.last("Σx>1>3>x(2)>+x(3)")) == .nameBeforeBrackets)
        #expect(
            try await Self.last("∂x>x(x+1)>") == (try Self.waiting(#"["derivative",["mul","x",["add","x",1]],"x"]"#)))
        #expect(
            try await Self.last("→x>0>x(x+1)") == (try Self.waiting(#"["limit",["mul","x",["add","x",1]],"x",0]"#)))
        let list = try await Self.last("f(x):x(1,2)")
        #expect(list.sentence == "This name is a value here and not a function, so it cannot be given a list.")
    }

    @Test func aBodyUsesTheDefinitionsAboveItAndItsParametersAreItsOwn() async throws {
        #expect(try await Self.value("a:3", "f(x):a*x", "f(2)") == (try Typed.number("6")))
        #expect(try await Self.value("f(x):x^2", "g(x):f(x)+1", "g(3)") == (try Typed.number("10")))
        #expect(try await Self.value("x:5", "f(x):x^2", "f(2)") == (try Typed.number("4")))
        #expect(try await Self.value("x:5", "f(x):x^2", "f(x)") == (try Typed.number("25")))
        #expect(try await Self.last("x:5", "f(x,y):x*y", "f(y,x)") == (try Self.waiting(#"["mul","y",5]"#)))
        #expect(try await Self.last("x:5", "f(x):∂x>x^2>>", "f(x+1)").sentence?.contains("integral by x") == true)
        // What a body says at a value is not what it simplifies to.
        #expect(
            try await Self.last("f(x):x/x", "f(0)") == (try LineState.answered(.divisionByZero, for: Self.over("0"))))
    }

    static func over(_ value: String) throws -> EngineRequest {
        try WorksheetModelTests.simplify(#"["div",\#(value),\#(value)]"#)
    }

    @Test func aNameIsNeverCapturedByAParameterOrATemplatesVariable() async throws {
        let sum = "f(x):Σk>1>3>k*x"
        #expect(try await Self.last(sum, "f(2)") == (try Self.waiting(#"["sum",["mul","k",2],"k",1,3]"#)))
        #expect(
            try await Self.last(sum, "f(k)")
                == (try LineState.refused(
                    .argumentCaptured(
                        parameter: VariableTests.name("x"), function: VariableTests.name("f"),
                        variable: VariableTests.name("k")))))
        #expect(
            try await Self.last(sum, "Σk>1>3>f(k)")
                == (try LineState.refused(
                    .argumentCaptured(
                        parameter: VariableTests.name("x"), function: VariableTests.name("f"),
                        variable: VariableTests.name("k")))))
        #expect(
            try await Self.last("f(x):x^2", "Σk>1>3>f(k)") == (try Self.waiting(#"["sum",["pow","k",2],"k",1,3]"#)))
        #expect(
            try await Self.last("f(x):x*k", "Σk>1>3>f(k)")
                == (try LineState.refused(.captured(VariableTests.name("f"), variable: VariableTests.name("k")))))
        #expect(try await Self.last("a:x+0", "f(x):a*x") == (try LineState.waitingForInput(VariableTests.name("a"))))
        #expect(
            try await Self.last("a:x", "f(x):a*x")
                == (try LineState.refused(
                    .capturedByParameter(VariableTests.name("a"), parameter: VariableTests.name("x")))))
        #expect(try await Self.last("f(k):Σk>1>k>k", "f(3)") == (try Self.waiting(#"["sum","k","k",1,3]"#)))
        #expect(try await Self.last("f(x):→x>x>x", "f(3)") == (try Self.waiting(#"["limit","x","x",3]"#)))
        // y is not a function of x in the body, so what it is given is not.
        let slope = "f(y):∂x>y*x>"
        #expect(
            try await Self.last(slope, "f(x)")
                == (try LineState.refused(
                    .argumentCaptured(
                        parameter: VariableTests.name("y"), function: VariableTests.name("f"),
                        variable: VariableTests.name("x")))))
        #expect(try await Self.last(slope, "f(2)") == (try Self.waiting(#"["derivative",["mul",2,"x"],"x"]"#)))
    }

    @Test func aParameterIsGivenAValueInTheLimitsOfADefiniteIntegral() async throws {
        #expect(
            try await Self.last("f(x):#0>x>x>x", "f(2)") == (try Self.waiting(#"["integral","x","x",0,2]"#)))
        // The parameter's own name is refused in a derivative once it has a value.
        let state = try await Self.last("x:3", "f(x):∂x>x^2>", "f(x)")
        #expect(
            state
                == (try LineState.refused(
                    .parameterIsVariable(VariableTests.name("x"), function: VariableTests.name("f")))))
    }

    @Test func callsAsDeepAsATreeAreWorkedOutOnASmallStack() throws {
        let depth = ExpressionTree.maximumDepth
        func nested(_ open: String) -> String {
            String(repeating: open, count: depth) + "2" + String(repeating: ")", count: depth)
        }
        let deepBody = String(repeating: "√", count: depth - 1) + "x"
        let roots = String(repeating: "√", count: depth - 1)
        for lines in [
            ["f(x):x+1", nested("f(")], ["f(x,y):x+y", nested("f(1,")], ["f(x):√√√x", nested("f(")],
            // A body as deep as a structure may be, called as deep as a tree.
            ["a(x):\(deepBody)", "b(x):a(a(a(x)))", "\(roots)b(2)"], ["f(x):x*x", nested("f(")],
        ] {
            let trees = try lines.map { try Keyed.tree($0) }
            #expect(
                SmallStack.run {
                    var worksheet = Worksheet()
                    for tree in trees {
                        guard
                            let next = try? worksheet.applying(
                                .insertLine(
                                    tree, origin: nil, section: worksheet.sections[0].id, index: worksheet.lines.count))
                        else { return false }
                        worksheet = next
                    }
                    switch worksheet.lines.last?.state {
                    case .waiting, .refused(.tooLarge): return true
                    default: return false
                    }
                }, "\(lines[0])")
        }
    }

    @Test func aNameIsAFunctionOrAValueAndTheFirstDefinitionStands() async throws {
        let name = try VariableTests.name("f")
        let value = try await Worksheet().keying("f:3", "f(x):x^2", "f(2)")
        #expect(value.lines[1].state == .refused(.definedTwice(name, isDrawnAsEquation: true)))
        #expect(Self.value(of: value.lines[2].state) == (try Typed.number("6")))
        let function = try await Worksheet().keying("f(x):x^2", "f:3", "f(2)")
        #expect(function.lines[1].state == .refused(.definedTwice(name, isDrawnAsEquation: false)))
        #expect(Self.value(of: function.lines[2].state) == (try Typed.number("4")))
        let left = try await function.changing(.removeLine(function.lines[0].id))
        #expect(Self.value(of: left.lines[1].state) == (try Typed.number("6")))
    }

    @Test func aFunctionTheEngineHasKeepsItsMeaning() async throws {
        let sine = try await Worksheet().typing(#"["define",["sin","x"],["pow","x",2]]"#, #"["sin",2]"#)
        #expect(sine.lines[0].state == (try LineState.refused(.functionIsBuiltIn(VariableTests.name("sin")))))
        #expect(sine.lines[0].state.sentence == "The name sin is a function already, so it cannot be defined.")
        #expect(sine.lines[1].state == (try Self.waiting(#"["sin",2]"#)))
    }

    @Test func theFunctionsTheEngineHasAreThoseItsBridgeNames() throws {
        let source = String(bytes: try CommittedFile.bytes("bridge/build.py"), encoding: .utf8)
        let table = try #require(
            try source?.firstMatch(of: Regex(#"\nFUNCTIONS = \{([^}]*)\}"#, as: (Substring, Substring).self))
        ).1
        let taken = table.matches(of: /"([a-z]+)":/).map { String($0.1) }
        #expect(taken.count == 22 && Set(taken) == Set(Name.engineFunctions.map(\.text)))
    }

    @Test func callsThatWouldGrowPastTheBoundsAreRefused() async throws {
        let nested = String(repeating: "f(", count: 24) + "2" + String(repeating: ")", count: 24)
        #expect(try await Self.last("f(x):x*x", nested) == .refused(.tooLarge))
        var worksheet = try await Worksheet().keying("a(x):x+x")
        for (name, before) in zip("bcdefghijklmnopq", "abcdefghijklmnop") {
            worksheet = try await worksheet.keying("\(name)(x):\(before)(\(before)(x))")
        }
        #expect(worksheet.lines.contains { $0.state == .refused(.tooLarge) })
    }
}
