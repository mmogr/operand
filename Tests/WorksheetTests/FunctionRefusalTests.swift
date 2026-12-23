import ExpressionCore
import Testing

@testable import Worksheet

/// A function or a name before brackets that cannot be used as it is typed
/// says why, in a sentence true of its case. Each line is typed key by key
/// (`Keyed`).
struct FunctionRefusalTests {
    @Test func aParameterOrATemplatesVariableSpeltAsAFunctionIsRefusedBeforeBrackets() async throws {
        let square = "f(x):x^2"
        let refused =
            "This name is a variable here and a function elsewhere. Put × between it and the brackets, or rename one."
        for line in ["g(f):f(2)", "g(f):f(2)^2", "Σf>1>3>f(2)", "#0>1>f(2)>f"] {
            let state = try await FunctionTests.last(square, line)
            #expect(
                FunctionTests.unreadable(state) == .variableSpeltAsAFunction && state.sentence == refused, "\(line)")
        }
        #expect(try await FunctionTests.value(square, "g(f):f*(2)", "g(5)") == (try Typed.number("10")))
        #expect(
            try await FunctionTests.last(square, "Σf>1>3>f>+f(2)")
                == (try FunctionTests.waiting(#"["add",["sum","f","f",1,3],["pow",2,2]]"#)))
    }

    @Test func aPowerOfAPowerOrOfAFactorialOfACallSaysWhereItsBracketsGo() async throws {
        for keys in ["f(2)^2>^3", "f(2)!^2"] {
            let state = try await FunctionTests.last("f(x):x+1", keys)
            #expect(FunctionTests.unreadable(state) == .powerInsideACall, "\(keys)")
            #expect(state.sentence?.hasSuffix("Put brackets around the whole call.") == true)
        }
        #expect(try await FunctionTests.value("f(x):x+1", "(f(2)^2)^3") == (try Typed.number("729")))
    }

    @Test func aParameterADerivativeOrAnIntegralIsOverIsGivenNoValue() async throws {
        for body in ["f(x):∂x>x^2>", "f(x):∫x^2>>x"] {
            let state = try await FunctionTests.last(body, "f(2)")
            #expect(
                state
                    == (try LineState.refused(
                        .parameterIsVariable(VariableTests.name("x"), function: VariableTests.name("f")))))
            #expect(
                state.sentence
                    == "The definition of f has a derivative or an indefinite integral by x, "
                    + "so nothing else can go in place of x.")
        }
        #expect(
            try await FunctionTests.last("f(x):∂x>x^2>", "f(x)")
                == (try FunctionTests.waiting(#"["derivative",["pow","x",2],"x"]"#)))
        #expect(
            try await FunctionTests.last("f(x):x^2", "∂x>f(x)>")
                == (try FunctionTests.waiting(#"["derivative",["pow","x",2],"x"]"#)))
        #expect(
            try await FunctionTests.last("f(x):x^2", "∂f>f>")
                == (try LineState.refused(.variableIsDefined(VariableTests.name("f")))))
    }

    @Test func aCaptureSaysWhatHoldsTheNameAndWhatTakesIt() async throws {
        let template = "The name g depends on k, which a template here takes as its own variable."
        #expect(try await FunctionTests.last("g(x):x+k", "Σk>1>3>g(k)").sentence == template)
        #expect(
            try await FunctionTests.last("f(x):Σk>1>3>x*k", "f(k)").sentence
                == "What f is given for x holds k, which the definition of f has as a variable of its own.")
        #expect(
            try await FunctionTests.last("g(x):x+k", "f(k):g(k)").sentence
                == "The name g depends on k, which is a parameter here.")
        #expect(
            try await FunctionTests.last("a:x", "f(x):a+x").sentence
                == "The name a depends on x, which is a parameter here.")
        #expect(
            try await FunctionTests.last("f(x):x^2", "∂f>f>").sentence
                == "The name f is defined in this section, so it cannot be a variable here.")
        #expect(
            try await FunctionTests.last("f(x):a*x", "a:2", "f(1)").sentence
                == "The name f depends on a, which is defined only below f.")
    }

    @Test func aCallOfAFunctionWhoseDefinitionIsRefusedPointsAtTheDefinition() async throws {
        let name = try VariableTests.name("f")
        for definition in ["f(x):g(x)", "f(x):x+", "f(x):f(x-1)", "f:2+"] {
            let state = try await FunctionTests.last(definition, "f(1)")
            #expect(state == .refused(.definitionRefused(name)), "\(definition)")
            #expect(state.sentence == "The line above that defines f is refused, so f cannot be used here.")
        }
        #expect(try await FunctionTests.value("f(x):x+", "f(x):x+1", "f(1)") == (try Typed.number("2")))
    }

    @Test func aFunctionUsedOtherwiseThanItIsDefinedSaysSo() async throws {
        let square = "f(x):x^2"
        #expect(FunctionTests.unreadable(try await FunctionTests.last(square, "f+1")) == .functionWithoutArguments)
        #expect(FunctionTests.unreadable(try await FunctionTests.last(square, "f()")) == .emptySlot)
        #expect(FunctionTests.unreadable(try await FunctionTests.last(square, "f(1,2)")) == .wrongArgumentCount)
        #expect(FunctionTests.unreadable(try await FunctionTests.last("f(x,y):x", "f(1)")) == .wrongArgumentCount)
        #expect(FunctionTests.unreadable(try await FunctionTests.last("f(x,x):x")) == .repeatedParameter)
        #expect(FunctionTests.unreadable(try await FunctionTests.last("f(2)")) == .nameBeforeBrackets)
        #expect(FunctionTests.unreadable(try await FunctionTests.last("f(2)^2")) == .nameBeforeBrackets)
    }

    @Test func aFunctionInTermsOfItselfIsRefused() async throws {
        #expect(
            try await FunctionTests.last("f(x):f(x-1)")
                == (try LineState.refused(.definesItself(VariableTests.name("f")))))
        #expect(
            try await FunctionTests.last("f(x):√f(x-1)")
                == (try LineState.refused(.definesItself(VariableTests.name("f")))))
        #expect(
            try await FunctionTests.last("f(x):f(x-1)", "f(2)")
                == (try LineState.refused(.definitionRefused(VariableTests.name("f"))))
        )
        // Of two that call each other, the first calls what no line above it
        // defines, and so is no use to the second.
        let pair = try await Worksheet().keying("f(x):g(x)", "g(x):f(x)", "g(1)")
        #expect(FunctionTests.unreadable(pair.lines[0].state) == .nameBeforeBrackets)
        #expect(pair.lines[1].state == (try LineState.refused(.definitionRefused(VariableTests.name("f")))))
        #expect(pair.lines[2].state == (try LineState.refused(.definitionRefused(VariableTests.name("g")))))
        #expect(
            try await FunctionTests.last("f(x):a*x", "a:f(1)")
                == (try LineState.refused(.definesItself(VariableTests.name("a")))))
        #expect(
            try await FunctionTests.last("f(x):a*x", "a:2", "f(1)")
                == (try LineState.refused(.definedBelow(VariableTests.name("f"), uses: VariableTests.name("a")))))
    }
}
