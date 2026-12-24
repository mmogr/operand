import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// A power or a factorial that would take long to make is refused by the
/// real engine before it is made, one that would not is made, and the
/// decimal of one that is refused is still given.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct LargePowerTests {
    private static let owner = RequestOwner(1)
    /// 1.000001 to the power 10⁸, a fraction of 600 million digits.
    private static let power = #"["pow",["decimal",1000001,6],100000000]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func simplify(_ expression: String) throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try structure(expression), arguments: [])
    }

    private static func approximate(_ expression: String) throws -> EngineRequest {
        EngineRequest(operation: .approximate, expression: try structure(expression), arguments: [try structure("10")])
    }

    @Test func aPowerThatWouldTakeLongToMakeIsRefusedAtOnceAndItsDecimalIsGiven() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        // 1.000001 put for x in x^100000000.
        let substitute = EngineRequest(
            operation: .substitute, expression: try Self.structure(#"["pow","x",100000000]"#),
            arguments: [try Self.structure(#""x""#), try Self.structure(#"["decimal",1000001,6]"#)])
        for request in [
            try Self.simplify(Self.power), try Self.simplify(#"["factorial",10000000]"#),
            try Self.simplify(#"["pow",["pow",3000,3000],3000]"#), substitute,
            // 7^(10⁹), a decimal of 845 million digits, and the sine of what is held.
            try Self.approximate(#"["pow",7,["pow",10,9]]"#), try Self.approximate(#"["sin",\#(Self.power)]"#),
        ] {
            await #expect(throws: EngineError.failed(.tooLarge), "\(request)") {
                try await queue.submit(request, for: Self.owner).result
            }
        }
        // 2.687982739×10⁴³, (1 + 10⁻⁴⁰)^(10⁴⁰), which is e to 39 digits, and
        // ln(2^82589933), which is 82589933·ln 2.
        let near = #"["pow",["add",1,["div",1,["pow",10,40]]],["pow",10,40]]"#
        for (expression, digits) in [
            (Self.power, #"["decimal",26879827394087344246158930004700000000000000,0]"#),
            (near, #"["decimal",271828182845904523536028747135,29]"#),
            (#"["ln",["pow",2,82589933]]"#, #"["decimal",572469792015847855884334699567,22]"#),
        ] {
            let decimal = try await queue.submit(try Self.approximate(expression), for: Self.owner).result
            let found = EngineResult.Form(try Self.structure(digits), isApproximate: true)
            #expect(decimal.forms == [found], "\(expression)")
        }
        // 5000!/4998!, of numbers of 16,000 digits, 1 to the power 10⁹, and
        // 131072!/131069!, of numbers of 2,000,000 bits.
        for (expression, number) in [
            (#"["div",["factorial",5000],["factorial",4998]]"#, "24995000"), (#"["pow",1,["pow",10,9]]"#, "1"),
            (#"["div",["factorial",131072],["factorial",131069]]"#, "2251748274339840"),
        ] {
            let made = try await queue.submit(try Self.simplify(expression), for: Self.owner).result
            let found = EngineResult.Form(try Self.structure(number), isApproximate: false)
            #expect(made.forms.first == found, "\(expression)")
        }
        // 4³⁰⁰⁰⁰⁰⁰ − 2⁶⁰⁰⁰⁰⁰⁰, each held as it is written, is 0: neither it
        // nor 0 over it is given a value.
        let nothing = #"["add",["pow",4,3000000],["mul",-1,["pow",2,6000000]]]"#
        for expression in [nothing, #"["div",0,\#(nothing)]"#] {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(expression)") {
                try await queue.submit(try Self.approximate(expression), for: Self.owner).result
            }
        }
    }

    /// The integral of x^10000000 keeps SymPy in its polynomials for longer
    /// than the test waits: a cancel stops it, and the engine takes the
    /// next, in less than 5 seconds of the processor's time.
    @Test func aRequestThatIsSlowForItsSizeIsStoppedByACancelAndTheEngineTakesTheNext() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let integral = #"["integral",["pow","x",10000000],"x",0,["decimal",1000001,6]]"#
        let slow = try ExamplesAfterCancelTests.Slow(try Self.simplify(integral))
        let cancelled = try await ExamplesAfterCancelTests.cancel(slow, at: .seconds(2), in: queue)
        let next = try await queue.submit(try Self.simplify(#"["pow",2,10]"#), for: Self.owner).result
        #expect(next.forms.first == EngineResult.Form(try Self.structure("1024"), isApproximate: false))
        #expect(ProcessorTime.ofProcess - cancelled < .seconds(5))
    }
}
