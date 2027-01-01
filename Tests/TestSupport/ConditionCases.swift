import EngineInterface

/// Where a result holds, in its encoded form as `EngineResult.Condition` documents
/// it: one of each shape it may have, and what is none, as a case of a result has them
/// and as a worksheet saved before version 10 does. `fixtures/expressions.json`
/// holds those of a case, so the bridge writes the first and neither it nor the app
/// takes the others.
public enum ConditionCases {
    /// What a case says, each with a name of its own.
    public static let inACase: [(name: String, encoded: String)] =
        held.filter { !$0.name.contains("name") } + [
            ("an equation", #"[["eq","k",2]]"#),
            ("four statements", #"[["eq","a",0],["eq","b",["pow","c",2]],["gt","d","c"],["ne","c",0]]"#),
            ("some values of a letter", #"[["some","a"]]"#),
            ("some values of three", #"[["some","A","P","r"]]"#),
            ("a statement, and some values of others", #"[["ne","a",0],["some","a","b"]]"#),
            ("a letter past another", #"[["gt","a","b"],["lt","b",3]]"#),
            ("two bounds of a letter from below and one from above", #"[["lt",["lt",0,"a"],3],["gt","a","b"]]"#),
            ("an integral to infinity", #"[["ne",["integral",["exp","t"],"t",["constant","infinity"],"a"],0]]"#),
        ]

    /// What no case says.
    public static let refusedInACase: [(name: String, encoded: String)] =
        refused.filter { !["four statements", "an equation"].contains($0.name) } + [
            (
                "nine statements",
                "[" + (1...9).map { #"["ne","a",\#($0)]"# }.joined(separator: ",") + "]"
            ),
            ("a name alone", #"["a"]"#),
            ("some values of nothing", #"[["some"]]"#),
            ("some values of a number", #"[["some",1]]"#),
            ("some values of a letter twice", #"[["some","a","a"]]"#),
            ("some values before a statement", #"[["some","a"],["ne","b",0]]"#),
            ("some values twice", #"[["some","a"],["some","b"]]"#),
            ("some values of letters out of their order", #"[["some","b","a"]]"#),
            ("one statement twice", #"[["ne","a",0],["ne","a",0]]"#),
            ("not equal before an inequality", #"[["ne","a",0],["gt","b",0]]"#),
            ("an inequality before an equation", #"[["gt","a",0],["eq","b",0]]"#),
            ("two letters out of their order", #"[["ne","b",0],["ne","a",0]]"#),
            ("a number less than a letter", #"[["lt",0,"a"]]"#),
            ("a number equal to a letter", #"[["eq",["constant","pi"],"a"]]"#),
            ("a number not equal to a letter", #"[["ne",["div",1,2],"a"]]"#),
            ("two bounds that make a chain", #"[["gt","a",0],["le","a",3]]"#),
            ("a chain that has not the first bound", #"[["lt",["lt",1,"a"],3],["gt","a",0]]"#),
            ("a chain about a number", #"[["lt",["lt","a",0],"b"]]"#),
            ("a chain with no name in one of its bounds", #"[["lt",["lt",0,1],"a"]]"#),
            ("less than infinity", #"[["lt","a",["constant","infinity"]]]"#),
            ("past minus infinity", #"[["lt",["lt",["mul",-1,["constant","infinity"]],"a"],3]]"#),
            ("a system", #"[["system",["eq","a",1],["eq","b",2]]]"#),
            ("a free number", #"[["gt",["mul","a",["free",1]],0]]"#),
            ("a numbered whole number", #"[["gt",["mul","a",["whole-number",1]],0]]"#),
        ]

    /// What a worksheet saved before version 10 says, each with a name of its own.
    public static let held: [(name: String, encoded: String)] = [
        ("an inequality", #"[["ge","b",0]]"#),
        ("two statements", #"[["gt",["add",1,"r"],0],["gt",["div","A","P"],0]]"#),
        ("not equal", #"[["ne","a",0]]"#),
        (
            "a chain",
            #"[["le",["le",["div",["mul",-1,["constant","pi"]],2],"a"],["div",["constant","pi"],2]]]"#
        ),
        ("three statements", #"[["le",["lt",0,"a"],1],["lt","c",["decimal",15,1]],["ne","b",["sqrt","c"]]]"#),
        ("one name", #"["a"]"#),
        ("names", #"["A","P","r"]"#),
    ]

    /// Each a list, so the first thing wrong with it is what it holds.
    public static let refused: [(name: String, encoded: String)] = [
        ("nothing", "[]"),
        ("four statements", #"[["gt","a",0],["gt","b",0],["gt","c",0],["gt","d",0]]"#),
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

    /// What a worksheet saved before version 10 may say in another order than a case has,
    /// or twice, with what a case says for it.
    public static let inAnotherOrder: [(saved: String, inACase: String)] = [
        (#"[["ne","b",0],["ne","a",0],["ne","b",0]]"#, #"[["ne","a",0],["ne","b",0]]"#),
        (
            #"[["ne",0,"b"],["lt",0,["add","a",1]],["gt","b","a"]]"#,
            #"[["gt","b","a"],["gt",["add","a",1],0],["ne","b",0]]"#
        ),
        (#"[["le","a",3],["gt","a",0]]"#, #"[["le",["lt",0,"a"],3]]"#),
        (#"[["ge",3,"a"],["ne","b",0],["lt","c","a"]]"#, #"[["le","a",3],["lt","c","a"],["ne","b",0]]"#),
        (#"[["lt",["lt",0,"a"],3],["gt","a",0]]"#, #"[["lt",["lt",0,"a"],3]]"#),
        (#"[["lt",["le","a",0],"b"]]"#, #"[["le","a",0],["gt","b",0]]"#),
        (
            #"[["lt",["lt","a",0],"b"],["lt",["lt","c",1],"d"],["ne","a",1]]"#,
            #"[["lt","a",0],["gt","b",0],["lt","c",1],["gt","d",1],["ne","a",1]]"#
        ),
        (#"["b","a","b"]"#, #"[["some","a","b"]]"#),
    ]

    /// A reply that gives 1 and says that it holds where `condition` does.
    static func reply(_ condition: String) -> [UInt8] {
        let result = #""checked":"symbolically","forms":[{"expression":1,"approximate":false}]"#
        return Array(
            #"{"version":\#(EngineCoding.version),"cases":[{"where":\#(condition),\#(result)}],"others":"not-given"}"#
                .utf8)
    }
}
