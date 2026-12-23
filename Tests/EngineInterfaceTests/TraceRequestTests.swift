import ExpressionCore
import Operations
import TestSupport
import Testing

@testable import EngineInterface

/// What a reply of the engine's says of a curve's height, and that a height
/// is asked for only where the engine's answer could be read.
@Suite(.timeLimit(.minutes(1)))
struct TraceRequestTests {
    private static let nameX = Name("x")!

    private static func whole(_ digits: String) -> Structure { .whole(WholeNumber(digits: digits)!) }

    private static func power(_ base: Structure, _ exponent: String) -> Structure {
        .operation(.pow, [base, whole(exponent)])
    }

    private static let two = Structure.decimal(WholeNumber(digits: "20")!, scale: 1)

    /// The engine as asked for the height of x² at 2.0, which answers `reply`,
    /// and the curve's height at each place.
    private static func height(
        _ reply: ScriptedEngine.Reply, _ curve: @escaping @Sendable (Double) -> Double? = { $0 }
    ) async throws -> TracedHeight {
        let asked = EngineRequest(operation: .approximate, expression: power(two, "2"), arguments: [whole("10")])
        let engine = ScriptedEngine(script: [asked: reply], curve: curve)
        return try await engine.trace(
            TraceRequest(power(.name(nameX), "2"), of: nameX, at: two, near: 2, hair: 0.001))
    }

    private static func result(_ form: Structure, isApproximate: Bool) -> ScriptedEngine.Reply {
        .result(EngineResult(.init(form, isApproximate: isApproximate), otherForms: [], check: .unchecked))
    }

    private static func shown(_ digits: String, isApproximate: Bool) throws -> TracedHeight {
        .value(DecimalForm(try whole(digits).exactValue()), isApproximate: isApproximate)
    }

    @Test func aRequestPutsTheNumberInAndAsksTheCurveAtThreePlaces() async throws {
        let four = try Self.shown("4", isApproximate: false)
        #expect(try await Self.height(Self.result(Self.whole("4"), isApproximate: false)) == four)
        // One of the three has a point, whichever it is.
        for place in [1.999, 2, 2.001] {
            let found = try await Self.height(Self.result(Self.whole("4"), isApproximate: false)) {
                $0 == place ? 1 : nil
            }
            #expect(found == four, "\(place)")
        }
        #expect(try await Self.height(Self.result(Self.whole("4"), isApproximate: false)) { _ in nil } == .noValue)
    }

    @Test func anApproximationWithoutTheDigitsShownIsNotKnown() async throws {
        let enough = "1234567890"
        #expect(
            try await Self.height(Self.result(Self.whole(enough), isApproximate: true))
                == Self.shown(enough, isApproximate: true))
        for digits in ["0", "123456789"] {
            #expect(try await Self.height(Self.result(Self.whole(digits), isApproximate: true)) == .notKnown)
        }
        #expect(
            try await Self.height(Self.result(Self.whole("0"), isApproximate: false))
                == Self.shown("0", isApproximate: false))
    }

    @Test func aHeightThatIsNotARealNumberIsNoValueWhereNothingIsDrawn() async throws {
        let imaginary = Self.result(.constant(.imaginaryUnit), isApproximate: true)
        #expect(try await Self.height(imaginary) { _ in nil } == .noValue)
        #expect(try await Self.height(imaginary) == .notKnown)
    }

    @Test func aHeightPastTheLargestDoubleIsAValueWithNoPointDrawn() async throws {
        let digits = "1" + String(repeating: "0", count: 308)
        #expect(
            try await Self.height(Self.result(Self.whole(digits), isApproximate: false)) { _ in nil }
                == Self.shown(digits, isApproximate: false))
    }

    @Test func aRefusalIsNoValueOrNotKnownAndACancelIsThrown() async throws {
        for (sentence, height) in [
            (Sentence.notDefined, TracedHeight.noValue), (.notFinite, .noValue), (.couldNotDoThis, .notKnown),
            (.tooLarge, .notKnown),
        ] {
            #expect(try await Self.height(.failure(sentence)) == height, "\(sentence)")
        }
        let asked = Task { try await Self.height(.held(.failure(.couldNotDoThis))) }
        asked.cancel()
        await #expect(throws: EngineError.cancelled) { try await asked.value }
    }

    /// The first has 40,000 digits.
    @Test func aPowerOfTooManyDigitsIsNeverAskedFor() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        let near = Structure.decimal(WholeNumber(digits: "1001")!, scale: 3)
        for expression in [
            Self.power(.name(Self.nameX), "10000"),
            .function(Name("sin")!, [Self.power(Self.power(.name(Self.nameX), "100"), "100")]),
            .operation(.pow, [.name(Self.nameX), Self.power(Self.whole("10"), "40000")]),
        ] {
            let request = TraceRequest(expression, of: Self.nameX, at: near, near: 1.001, hair: 0.0001)
            #expect(try await engine.trace(request) == .notKnown)
        }
        #expect(await engine.events.allSatisfy { if case .began = $0 { false } else { true } })
    }

    @Test func theDigitsOfAPowerAreCountedFromItsBaseAndItsExponent() {
        let near = Structure.decimal(WholeNumber(digits: "101")!, scale: 2)
        #expect(Self.power(near, "1000").mostDigits == 3_004)
        #expect(Structure.operation(.factorial, [Self.whole("1000")]).mostDigits == 4_000)
        #expect(Structure.function(Name("gamma")!, [Self.whole("200000")]).mostDigits > 1e6)
        // No exact power has a root for its exponent.
        #expect(Structure.operation(.pow, [near, .operation(.sqrt, [Self.whole("2")])]).mostDigits == 4)
        #expect(Structure.operation(.pow, [near, .operation(.div, [Self.whole("9"), near])]).mostDigits < 40)
    }
}
