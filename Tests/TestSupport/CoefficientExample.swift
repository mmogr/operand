import EngineInterface
import ExpressionCore
import Operations

/// What a line whose answer has a negative coefficient asks the engine, with
/// the result it is to give and what that is drawn as. The worksheet's tests
/// hold that typed lines ask exactly these and draw the results so, and the
/// engine's tests that the real engine answers them so: the two halves meet
/// here, as the engine's tests may not import the worksheet.
public struct CoefficientExample: Sendable {
    public let request: EngineRequest
    /// The result's first form, in the encoded form.
    public let answer: String
    /// The nodes the first form is drawn from, in order.
    public let drawn: [NodeKind]

    /// 1 − 2x, which is 1 − 2x.
    public static func typed() throws -> CoefficientExample {
        try example(#"["add",1,["mul",-2,"x"]]"#, gives: #"["add",1,["mul",-2,"x"]]"#, 1, 2)
    }

    /// 9 − xa where a is 8, which is 9 − 8x.
    public static func worked() throws -> CoefficientExample {
        try example(#"["add",9,["mul",-1,"x",8]]"#, gives: #"["add",9,["mul",-8,"x"]]"#, 9, 8)
    }

    /// `expression` simplified to `answer`, drawn as `first` − `second` x.
    private static func example(
        _ expression: String, gives answer: String, _ first: Int, _ second: Int
    ) throws -> CoefficientExample {
        let structure = try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
        return CoefficientExample(
            request: EngineRequest(operation: .simplify, expression: structure, arguments: []), answer: answer,
            drawn: [.digit(Digit(first)!), .minus, .digit(Digit(second)!), .name(Name("x")!)])
    }
}
