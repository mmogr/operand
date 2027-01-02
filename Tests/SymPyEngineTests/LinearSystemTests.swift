import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Linear equations in several unknowns, asked of the real engine: each case
/// of an answer comes back as the engine wrote it, and one that takes seconds
/// is stopped by a cancel.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct LinearSystemTests {
    private static let owner = RequestOwner(1)

    /// Equations, the unknowns they are asked for, and what is said of them.
    private struct Example {
        let rows: [String], unknowns: [String], cases: [String], others: String

        init(_ rows: [String], for unknowns: [String] = ["x", "y"], is cases: [String], others: String = "") {
            (self.rows, self.unknowns, self.cases, self.others) = (rows, unknowns, cases, others)
        }
    }

    private static func request(_ rows: [String], _ unknowns: [String]) throws -> EngineRequest {
        let names = unknowns.map { "\"\($0)\"" }.joined(separator: ",")
        let asked = #""expression":["system",\#(rows.joined(separator: ","))],"arguments":[["list",\#(names)]]"#
        return try EngineRequest(encoded: Array(#"{"version":6,"operation":"solve",\#(asked)}"#.utf8))
    }

    /// What a case says where each unknown has a value.
    private static func solved(_ values: KeyValuePairs<String, String>) -> String {
        let each = values.map { #"["eq","\#($0.key)",\#($0.value)]"# }.joined(separator: ",")
        return #""checked":"symbolically","forms":[{"expression":["system",\#(each)],"approximate":false}]"#
    }

    private static let sum = #"["eq",["add","x","y"],3]"#, difference = #"["eq",["add","x",["mul",-1,"y"]],1]"#

    @Test func oneSolutionNoneAndNoEndOfThemComeBackEachAsItsCases() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let free = #"["free",1]"#
        let half = #"["div",["mul",-1,["free",1]],2]"#
        let examples = [
            Example([Self.sum, Self.difference], is: [Self.solved(["x": "2", "y": "1"])]),
            Example([Self.sum, #"["eq",["add","x","y"],4]"#], is: [#""failed":"no-solution""#]),
            Example(
                [#"["eq",["add","x","y","z"],6]"#, #"["eq",["add","x",["mul",-1,"y"]],2]"#], for: ["x", "y", "z"],
                is: [Self.solved(["x": #"["add",4,\#(half)]"#, "y": #"["add",2,\#(half)]"#, "z": free])]),
            Example(
                [#"["eq",["add","x","y"],1]"#, #"["eq",["add",["mul",2,"x"],["mul",2,"y"]],"k"]"#],
                is: [
                    #""where":[["ne","k",2]],"failed":"no-solution""#,
                    #""where":[["eq","k",2]],"# + Self.solved(["x": #"["add",1,["mul",-1,\#(free)]]"#, "y": free]),
                ]),
            Example(
                [#"["eq",["div","x","a"],1]"#, #"["eq","y",2]"#],
                is: [
                    #""where":[["ne","a",0]],"# + Self.solved(["x": #""a""#, "y": "2"]),
                    #""where":[["eq","a",0]],"failed":"not-defined""#,
                ]),
            Example(
                [#"["eq",["mul",["sin","a"],"x"],1]"#, #"["eq","y",2]"#],
                is: [#""where":[["ne",["sin","a"],0]],"# + Self.solved(["x": #"["div",1,["sin","a"]]"#, "y": "2"])],
                others: #","others":"not-given""#),
        ]
        for example in examples {
            let request = try Self.request(example.rows, example.unknowns)
            let said = example.cases.map { "{\($0)}" }.joined(separator: ",")
            let reply = try EngineReply(
                encoded: Array(#"{"version":6,"cases":[\#(said)]\#(example.others)}"#.utf8), to: request)
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(.result(result) == reply, "\(example.rows)")
        }
        let product = try Self.request([Self.sum, #"["eq",["mul","x","y"],2]"#], ["x", "y"])
        await #expect(throws: EngineError.failed(.cannotSolve)) {
            try await queue.submit(product, for: Self.owner).result
        }
    }

    @Test func anUnknownMatrixComesBackAsAMatrixInEachCase() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let one = #"["matrix",[1,0],[0,1]]"#
        let singular = #"["matrix",[1,2],[2,4]]"#
        func solved(_ rows: String) -> String {
            #""checked":"symbolically","forms":[{"expression":["eq","X",["matrix",\#(rows)]],"approximate":false}]"#
        }
        let free = (1...2).map { #"["add",\#($0),["mul",-2,["free",\#($0)]]]"# }.joined(separator: ",")
        let examples = [
            (#"["eq",["mul",["matrix",[1,2],[3,4]],"X"],["matrix",[5,6],[7,8]]]"#, [solved("[-3,-4],[4,5]")]),
            (#"["eq",["mul","X",["matrix",[1,2],[3,4]]],["matrix",[5,6],[7,8]]]"#, [solved("[-1,2],[-2,3]")]),
            (#"["eq",["mul",\#(singular),"X"],\#(one)]"#, [#""failed":"no-solution""#]),
            (#"["eq",["mul",\#(singular),"X"],\#(singular)]"#, [solved(#"[\#(free)],[["free",1],["free",2]]"#)]),
            (
                #"["eq",["mul","a","X"],\#(one)]"#,
                [
                    #""where":[["ne","a",0]],"# + solved(#"[["div",1,"a"],0],[0,["div",1,"a"]]"#),
                    #""where":[["eq","a",0]],"failed":"no-solution""#,
                ]
            ),
        ]
        func request(_ equation: String) throws -> EngineRequest {
            let asked = #""expression":\#(equation),"arguments":[["matrix-of","X",2,2]]"#
            return try EngineRequest(encoded: Array(#"{"version":6,"operation":"solve",\#(asked)}"#.utf8))
        }
        for (equation, cases) in examples {
            let request = try request(equation)
            let said = cases.map { "{\($0)}" }.joined(separator: ",")
            let reply = try EngineReply(encoded: Array(#"{"version":6,"cases":[\#(said)]}"#.utf8), to: request)
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(.result(result) == reply, "\(equation)")
        }
        let square = try request(#"["eq",["mul","X","X"],\#(one)]"#)
        await #expect(throws: EngineError.failed(.cannotSolve)) {
            try await queue.submit(square, for: Self.owner).result
        }
    }

    /// Ten equations in ten unknowns with √2, √3 and π in each number take
    /// seconds: a cancel stops them, and the engine takes the next request, in
    /// less than a second of the processor's time.
    @Test func tenEquationsInTenUnknownsAreStoppedByACancelWithinASecond() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let names = ["p", "q", "r", "s", "u", "v", "w", "x", "y", "z"]
        var state = 7
        func times(_ number: String) -> String {
            state = state * 75 % 65_537
            return #"["mul",\#(state % 9 + 1),\#(number)]"#
        }
        let rows = names.indices.map { row in
            let terms = names.map { name in
                let numbers = ["7", #"["sqrt",2]"#, #"["sqrt",3]"#, #"["constant","pi"]"#].map(times)
                return #"["mul",["add",\#(numbers.joined(separator: ","))],"\#(name)"]"#
            }
            return #"["eq",["add",\#(terms.joined(separator: ","))],\#(row + 1)]"#
        }
        let long = try ExamplesAfterCancelTests.Slow(try Self.request(rows, names))
        for depth in [Duration.milliseconds(100), .milliseconds(800)] {
            let cancelled = try await ExamplesAfterCancelTests.cancel(long, at: depth, in: queue)
            let after = try Self.request([Self.sum, Self.difference], ["x", "y"])
            let next = try await queue.submit(after, for: Self.owner).result
            #expect(next.cases.count == 1)
            #expect(ProcessorTime.ofProcess - cancelled < .seconds(1), "\(depth)")
        }
    }
}
