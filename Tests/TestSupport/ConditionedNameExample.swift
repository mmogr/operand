import EngineInterface
import ExpressionCore

/// Lines that use a name whose answer says where it holds, F for ∫ e^(ax) dx,
/// and what each asks the engine: what the name was typed as, so that the
/// engine says where the line holds or refuses it. The worksheet's tests hold
/// that typed lines ask exactly these, and the engine's tests that the real
/// engine answers them so: the two halves meet here, as the engine's tests
/// may not import the worksheet.
public struct ConditionedNameExample: Sendable {
    /// The line typed, in the encoded form.
    public let line: String
    public let request: EngineRequest
    /// What the engine gives, or `nil` where it could not do it.
    public let result: EngineResult?

    /// The definition of F first, then the lines below it, G for F + 2 among them.
    public static func all() throws -> [ConditionedNameExample] {
        let whole = #"["integral",["exp",["mul","a","x"]],"x"]"#
        let (power, second) = (#"["exp",["mul","a","x"]]"#, #"["add",\#(whole),2]"#)
        return [
            try example(#"["define","F",\#(whole)]"#, asks: whole, gives: #"["div",\#(power),"a"]"#),
            try example(#""F""#, asks: whole, gives: #"["div",\#(power),"a"]"#),
            try example(
                #"["add","F",1]"#, asks: #"["add",\#(whole),1]"#, gives: #"["div",["add","a",\#(power)],"a"]"#),
            // e^(ax) is not a times the integral where a is 0, and has a value there.
            try example(#"["mul","a","F"]"#, asks: #"["mul","a",\#(whole)]"#, gives: nil),
            try example(
                #"["define","G",["add","F",2]]"#, asks: second, gives: #"["add",2,["div",\#(power),"a"]]"#),
            try example(
                #"["mul",3,"G"]"#, asks: #"["mul",3,\#(second)]"#,
                gives: #"["add",6,["div",["mul",3,\#(power)],"a"]]"#),
            try example(#"["mul","a","G"]"#, asks: #"["mul","a",\#(second)]"#, gives: nil),
        ]
    }

    private static func example(
        _ line: String, asks asked: String, gives form: String?
    ) throws -> ConditionedNameExample {
        let isNot0 = try EngineResult.Condition.decode(in: Array(#"[["ne","a",0]]"#.utf8), at: 0, .before).condition
        return ConditionedNameExample(
            line: line,
            request: EngineRequest(operation: .simplify, expression: try structure(asked), arguments: []),
            result: try form.map { EngineResult(.init(try structure($0)), check: .numeric, onlyWhere: isNot0) })
    }

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }
}
