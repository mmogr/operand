import EngineInterface
import ExpressionCore
import Testing

/// An integral with a letter in it or for an end is given through the real
/// engine for every value of the letter, or says for which it holds, and one
/// that has no value is given none.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct DefiniteIntegralTests {
    private static let owner = RequestOwner(1)
    private static let halfTurn = #"["constant","pi"]"#
    private static let infinity = #"["constant","infinity"]"#
    private static let square = #"["pow","x",2]"#

    /// An integral in x.
    private static func integral(_ line: String, _ low: String, _ high: String) throws -> EngineRequest {
        try request("simplify", #"["integral",\#(line),"x",\#(low),\#(high)]"#, "")
    }

    private static func request(
        _ operation: String, _ expression: String, _ arguments: String
    ) throws -> EngineRequest {
        let asked = #""operation":"\#(operation)","expression":\#(expression)"#
        return try EngineRequest(encoded: Array(#"{"version":6,\#(asked),"arguments":[\#(arguments)]}"#.utf8))
    }

    private static func result(_ form: String, _ condition: String?) throws -> EngineResult {
        let form = try Structure(encoded: Array(#"{"version":1,"expression":\#(form)}"#.utf8))
        let said = try condition.map { try EngineResult.Condition.decode(in: Array($0.utf8), at: 0, .before).condition }
        return EngineResult(.init(form), check: .numeric, onlyWhere: said)
    }

    /// Each form has no jump: its inverted tangent is of what has no pole.
    @Test func anIntegralOfWavesToALetterHoldsMoreThanATurnAway() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let turned = #"["atan",["div",["sin","a"],["add",["cos","a"],["sqrt",3],2]]]"#
        let level = #"["mul",["sqrt",["add",["pow","a",2],1]],["abs","a"]]"#
        let double = #"["mul",2,["sqrt",["add",["pow","a",2],1]],["abs","a"]]"#
        let under = #"["add",["mul",2,["pow","a",2]],\#(double),["mul",2,["pow",["sin","a"],2]]]"#
        for (line, form, condition) in [
            (
                #"["div",1,["add",2,["cos","x"]]]"#,
                #"["div",["mul",["sqrt",3],["add","a",["mul",-2,\#(turned)]]],3]"#, nil
            ),
            (
                #"["div",1,["add",["pow",["sin","x"],2],["pow","a",2]]]"#,
                #"["div",["add","a",["atan",["div",["sin",["mul",2,"a"]],\#(under)]]],\#(level)]"#,
                #"[["ne","a",0]]"#
            ),
        ] {
            let found = try await queue.submit(try Self.integral(line, "0", #""a""#), for: Self.owner).result
            #expect(try found == Self.result(form, condition), "\(line)")
        }
    }

    @Test func anIntegralOfWavesSaysWhichEndsHaveNoPoleBetweenThem() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let found = try await queue.submit(try Self.integral(#"["tan","x"]"#, "0", #""a""#), for: Self.owner).result
        let turn = #"[["lt",["lt",["div",["mul",-1,\#(Self.halfTurn)],2],"a"],["div",\#(Self.halfTurn),2]]]"#
        #expect(try found == Self.result(#"["mul",-1,["ln",["cos","a"]]]"#, turn))
        // Half a turn on this is its own inverse, which has its poles where this is 0.
        let wave = #"["div",["add",1,["mul",-1,["cos","x"]]],["add",1,["cos","x"]]]"#
        let inverted = try await queue.submit(try Self.integral(wave, "0", #""a""#), for: Self.owner).result
        let whole = #"[["lt",["lt",["mul",-1,\#(Self.halfTurn)],"a"],\#(Self.halfTurn)]]"#
        #expect(try inverted == Self.result(#"["add",["mul",-1,"a"],["mul",2,["tan",["div","a",2]]]]"#, whole))
        let over = try Self.integral(#"["tan",["add",5,["mul",-1,"x"]]]"#, "0", #"["div",\#(Self.halfTurn),2]"#)
        await #expect(throws: EngineError.failed(.doesNotConverge)) {
            try await queue.submit(over, for: Self.owner).result
        }
        // What is put in or found for a is held to that: of π/4 and each half turn from it π/4 alone is one.
        let line = #"["integral",["tan","x"],"x",0,"a"]"#
        let area = #"["eq",["integral",["pow",["cos","x"],-2],"x",0,"a"],1]"#
        for (operation, expression, arguments, error) in [
            ("substitute", line, #""a",4"#, EngineError.failed(.doesNotConverge)),
            ("solve", area, #""a""#, EngineError.failed(.checkFailed)),
        ] {
            await #expect(throws: error, "\(operation)") {
                try await queue.submit(try Self.request(operation, expression, arguments), for: Self.owner).result
            }
        }
    }

    @Test func anIntegralOverAPoleOrTooLargeFarOffDoesNotConverge() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let beside = #"["add","x",["mul",-1,["div",1,2]]]"#
        for (line, low, high) in [
            (#"["div",["cos",["pow",\#(beside),2]],\#(beside)]"#, "0", "1"),
            (#"["div",\#(Self.square),["add",\#(Self.square),["pow","b",2]]]"#, "1", Self.infinity),
            (#"["div",["add",["mul","a","x"],"b"],["add",\#(Self.square),2]]"#, "1", Self.infinity),
        ] {
            await #expect(throws: EngineError.failed(.doesNotConverge), "\(line)") {
                try await queue.submit(try Self.integral(line, low, high), for: Self.owner).result
            }
        }
        // One whose line is 0 as often as what it is divided by, and one that swings, have a value.
        let half = try Self.integral(#"["div",["sin","x"],"x"]"#, "0", Self.infinity)
        let found = try await queue.submit(half, for: Self.owner).result
        #expect(try found.forms == Self.result(#"["div",\#(Self.halfTurn),2]"#, nil).forms)
    }

    /// The first is by an antiderivative whose slope is minus the line below 2, and its real part had the other sign.
    @Test func anIntegralWhoseAntiderivativeJumpsIsTheLines() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let under = #"["add",6,["mul",-3,"x"]]"#
        for (line, low, high, form) in [
            (
                #"["mul",["add",8,["mul",-4,"x"]],["sqrt",\#(under)]]"#, "1", "4",
                #"["add",["div",["mul",8,["sqrt",3]],5],["div",["mul",-32,["sqrt",6],["constant","i"]],5]]"#
            ),
            (#"["ln","x"]"#, "-1", "1", #"["add",-2,["mul",["constant","i"],\#(Self.halfTurn)]]"#),
        ] {
            let found = try await queue.submit(try Self.integral(line, low, high), for: Self.owner).result
            #expect(try found.forms == Self.result(form, nil).forms, "\(line)")
        }
        let untold = try Self.integral(#"["ln",["ln","x"]]"#, "-3", "1")
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(untold, for: Self.owner).result
        }
    }

    @Test func anIntegralWithALetterIsRightWhereItsAntiderivativeWouldJump() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let line = #"["ln",["add","p",["mul",-1,"x"]]]"#
        let found = try await queue.submit(try Self.integral(line, "1", "3"), for: Self.owner).result
        let (near, far) = (#"["ln",["add","p",-1]]"#, #"["ln",["add","p",-3]]"#)
        let form =
            #"["add",["mul",-1,"p",\#(far)],["mul","p",\#(near)],["mul",3,\#(far)],["mul",-1,\#(near)],-2]"#
        #expect(try found == Self.result(form, nil))
    }

    @Test func anIntegralWithALetterSaysWhereItHasNoPole() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let apart = #"["add","a",-10]"#
        for (line, high, form, condition) in [
            (
                #"["pow",["add","x",["mul",-1,"a"]],-2]"#, "10", #"["div",10,["mul","a",\#(apart)]]"#,
                #"[["gt",["mul","a",\#(apart)],0]]"#
            ),
            (
                #"["div",1,["add","x","a"]]"#, "1", #"["add",["mul",-1,["ln","a"]],["ln",["add","a",1]]]"#,
                #"[["gt",["mul","a",["add","a",1]],0]]"#
            ),
            // What it is divided by is 0 at a², where what is over that is 0 as well.
            (
                #"["div",["add","x",["mul",-1,["pow","a",2]]],["add",["sqrt","x"],["mul",-1,"a"]]]"#, "4",
                #"["add",["mul",4,"a"],["div",16,3]]"#, nil
            ),
        ] {
            let found = try await queue.submit(try Self.integral(line, "0", high), for: Self.owner).result
            #expect(try found == Self.result(form, condition), "\(line)")
        }
        // Where this has one between 0 and 2 is no short statement, and what cannot say where it holds is refused.
        let under = #"["add",\#(Self.square),["mul",-1,"a","x"],1]"#
        let long = try Self.integral(#"["div",1,\#(under)]"#, "0", "2")
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(long, for: Self.owner).result
        }
    }
}
