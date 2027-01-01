import EngineInterface
import ExpressionCore
import Testing

/// A root of a number with a root in it comes through the real engine without
/// the outer one, where it can be written so and is no longer for it.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct NestedRootTests {
    private static let owner = RequestOwner(1)
    private static let two = #"["sqrt",2]"#
    private static let number = #"["add",3,["mul",2,\#(two)]]"#

    private static func form(
        _ line: String, _ operation: String = "simplify", _ argument: String = ""
    ) async throws -> Structure? {
        let asked = #""operation":"\#(operation)","expression":\#(line),"arguments":[\#(argument)]"#
        let request = try EngineRequest(encoded: Array(#"{"version":5,\#(asked)}"#.utf8))
        let result = try await EngineQueue(EngineContractTests.engine).submit(request, for: Self.owner).result
        return result.forms.first?.expression
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    @Test func aRootOfANumberWithARootIsWrittenWithoutTheOuterOne() async throws {
        let whole = #"["add",1,\#(Self.two)]"#
        for (line, form) in [
            (#"["sqrt",\#(Self.number)]"#, whole),
            (#"["root",["add",7,["mul",5,\#(Self.two)]],3]"#, whole),
            // One that is longer without stays.
            (#"["sqrt",["add",["sqrt",3],2]]"#, #"["sqrt",["add",["sqrt",3],2]]"#),
        ] {
            #expect(try await Self.form(line) == Self.structure(form), "\(line)")
        }
        let less = #"["add",["mul",-1,\#(Self.two)],-1]"#
        #expect(
            try await Self.form(#"["eq",["pow","x",2],\#(Self.number)]"#, "solve", #""x""#)
                == Self.structure(#"["list",["eq","x",\#(less)],["eq","x",\#(whole)]]"#))
    }

    @Test func anIntegralWhoseTermsCancelForItIsGivenInOne() async throws {
        let line = #"["div",1,["add",1,["pow",["sin","x"],2]]]"#
        let turn = #"["constant","pi"]"#
        #expect(
            try await Self.form(#"["integral",\#(line),"x",0,["mul",2,\#(turn)]]"#)
                == Self.structure(#"["mul",\#(Self.two),\#(turn)]"#))
    }
}
