import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// An integral with a letter that has one form for nearly every value of it,
/// and another at a value of it, is given in the first through the real
/// engine, and says which value it leaves out.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct PiecesTests {
    private static let owner = RequestOwner(1)
    private static let power = #"["exp",["mul","a","x"]]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func request(
        _ operation: String, _ expression: String, _ arguments: String...
    ) throws -> EngineRequest {
        let asked = #""operation":"\#(operation)","expression":\#(expression)"#
        return try EngineRequest(
            encoded: Array(#"{"version":6,\#(asked),"arguments":[\#(arguments.joined(separator: ","))]}"#.utf8))
    }

    @Test func anIntegralInPiecesSaysWhichValuesItLeavesOut() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let area = #"["div",["add",["pow",2,["add","a",1]],-1],["add","a",1]]"#
        let whole = #"["integral",\#(Self.power),"x"]"#
        let longer = #"["div",["add","a",\#(Self.power)],"a"]"#
        for (request, form, condition) in [
            (try Self.request("integrate", Self.power, #""x""#), #"["div",\#(Self.power),"a"]"#, #"[["ne","a",0]]"#),
            (try Self.request("simplify", #"["integral",["pow","x","a"],"x",1,2]"#), area, #"[["ne","a",-1]]"#),
            (try Self.request("simplify", #"["add",1,\#(whole)]"#), longer, #"[["ne","a",0]]"#),
        ] {
            let result = try await queue.submit(request, for: Self.owner).result
            let said = try EngineResult.Condition.decode(in: Array(condition.utf8), at: 0, .before).condition
            #expect(
                result == EngineResult(.init(try Self.structure(form)), check: .numeric, onlyWhere: said), "\(form)")
        }
    }

    @Test func oneThatWouldHaveAValueWhereItDoesNotHoldIsRefused() async throws {
        let line = try Self.request("simplify", #"["mul","a",["integral",\#(Self.power),"x"]]"#)
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await EngineQueue(EngineContractTests.engine).submit(line, for: Self.owner).result
        }
    }

    @Test func oneOfAPowerIsGivenOnlyWhereItIsShownToHaveNoPole() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let less = #"["add","n",["mul",-1,"m"]]"#
        let given = try await queue.submit(
            try Self.request("simplify", #"["integral",["pow","x",\#(less)],"x",1,2]"#), for: Self.owner
        ).result
        #expect(given.onlyWhere != nil)
        // Where n is 0, m is 2 and t is −1 the line has a pole between the ends, and an answer would have a value.
        for (power, low, high) in [(less, "1", #""t""#), (#""n""#, #""a""#, #""b""#), (#""n""#, "0", "1")] {
            let line = try Self.request("simplify", #"["integral",["pow","x",\#(power)],"x",\#(low),\#(high)]"#)
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(power) \(low)") {
                try await queue.submit(line, for: Self.owner).result
            }
        }
    }

    /// The worksheet's tests hold that the lines ask these.
    @Test func aLineThatUsesANameWithAConditionSaysWhereItHoldsOrIsRefused() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for example in try ConditionedNameExample.all() {
            let submission = await queue.submit(example.request, for: Self.owner)
            if let expected = example.result {
                #expect(try await submission.result == expected, "\(example.line)")
            } else {
                await #expect(throws: EngineError.failed(.couldNotDoThis), "\(example.line)") {
                    try await submission.result
                }
            }
        }
    }
}
