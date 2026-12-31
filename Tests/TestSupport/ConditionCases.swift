import EngineInterface

/// Where a result holds, in its encoded form as `EngineResult.Condition` documents
/// it: one of each shape it may have, and what is none. `fixtures/expressions.json`
/// holds both, so the bridge writes the first and neither it nor the app takes the
/// others.
public enum ConditionCases {
    /// Each with a name of its own.
    public static let held: [(name: String, encoded: String)] = [
        ("an inequality", #"[["ge","b",0]]"#),
        ("two statements", #"[["gt",["div","A","P"],0],["gt",["add",1,"r"],0]]"#),
        ("not equal", #"[["ne","a",0]]"#),
        (
            "a chain",
            #"[["le",["le",["div",["mul",-1,["constant","pi"]],2],"a"],["div",["constant","pi"],2]]]"#
        ),
        ("three statements", #"[["le",["lt",0,"a"],1],["ne","b",["sqrt","c"]],["lt","c",["decimal",15,1]]]"#),
        ("one name", #"["a"]"#),
        ("names", #"["A","P","r"]"#),
    ]

    /// Each a list, so the first thing wrong with it is what it holds.
    public static let refused: [(name: String, encoded: String)] = [
        ("nothing", "[]"),
        ("four statements", #"[["gt","a",0],["gt","b",0],["gt","c",0],["gt","d",0]]"#),
        ("one statement twice", #"[["ne","a",0],["ne","a",0]]"#),
        ("one name twice", #"["a","b","a"]"#),
        ("a statement and a name", #"[["gt","a",0],"b"]"#),
        ("a name and a statement", #"["b",["gt","a",0]]"#),
        ("no name in it", #"[["gt",["constant","pi"],0]]"#),
        ("an equation", #"[["eq","a",0]]"#),
        ("a number", "[1]"),
        ("a function", #"[["sin","a"]]"#),
        ("a chain from its greatest down", #"[["ge",["ge",1,"a"],0]]"#),
        ("a chain both ways", #"[["le",["ge","a",0],1]]"#),
        ("a chain on the right", #"[["le",0,["le","a",1]]]"#),
        ("a chain of three", #"[["le",["le",["le",0,"a"],"b"],1]]"#),
        ("a chain with not equal in it", #"[["le",["ne","a",0],1]]"#),
        ("not equal to a relation", #"[["ne","a",["lt","b",0]]]"#),
        ("a list in a side", #"[["gt",["list","a","b"],0]]"#),
        ("a system in a side", #"[["gt",["system",["eq","a",1],["eq","b",2]],0]]"#),
        ("a relation inside a side", #"[["gt",["add",1,["gt","a",0]],0]]"#),
        ("a matrix in a side", #"[["gt",["determinant",["matrix",["a"]]],0]]"#),
        ("any whole number", #"[["gt",["mul","a",["constant","whole-number"]],0]]"#),
    ]

    /// A reply that gives 1 and says that it holds where `condition` does.
    static func reply(_ condition: String) -> [UInt8] {
        let result = #""forms":[{"expression":1,"approximate":false}],"checked":"symbolically""#
        return Array(#"{"version":\#(EngineCoding.version),\#(result),"only-where":\#(condition)}"#.utf8)
    }
}
