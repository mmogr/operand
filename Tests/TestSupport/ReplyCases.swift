import EngineInterface

/// Answers written by hand, each with what was asked and in its encoded form, of
/// every kind there is; and beside them replies that are none, each one change from an
/// answer. `fixtures/expressions.json` holds both, so the app and the bridge read and
/// write the first the same, and neither takes one of the others.
public enum ReplyCases {
    public struct Case: Sendable {
        public let name: String
        public let request: [UInt8]
        public let reply: [UInt8]

        public init(name: String, request: [UInt8], reply: [UInt8]) {
            (self.name, self.request, self.reply) = (name, request, reply)
        }
    }

    /// What is asked: an operation, what it is of and its argument, if it has one.
    struct Asked {
        let operation: String
        let expression: String
        let argument: String?

        init(_ expression: String, for argument: String) {
            (operation, self.expression, self.argument) = ("solve", expression, argument)
        }

        init(simplify expression: String) { (operation, self.expression, argument) = ("simplify", expression, nil) }

        var encoded: [UInt8] {
            Array(
                (#"{"version":\#(EngineCoding.version),"operation":"\#(operation)","expression":\#(expression),"#
                    + #""arguments":[\#(argument ?? "")]}"#).utf8)
        }
    }

    static func reply(_ body: String) -> [UInt8] {
        Array(#"{"version":\#(EngineCoding.version),\#(body)}"#.utf8)
    }

    /// The one form of a case, checked symbolically.
    static func gives(_ form: String, also remarks: String = "") -> String {
        let said = remarks.isEmpty ? "" : #","remarks":[\#(remarks)]"#
        return #""checked":"symbolically","forms":[{"expression":\#(form),"approximate":false}]\#(said)"#
    }

    // The questions, each used by several of the cases below.
    static let line = Asked(
        #"["system",["eq",["add","x","y"],1],["eq",["add",["mul",2,"x"],["mul",2,"y"]],"k"]]"#,
        for: #"["list","x","y"]"#)
    static let pair = Asked(
        #"["system",["eq",["add","x","y"],3],["eq",["mul","x","y"],2]]"#, for: #"["list","x","y"]"#)
    static let root = Asked(#"["eq",["add",["sqrt","x"],"y"],3]"#, for: #"["list","x","y"]"#)
    static let matrix = Asked(
        #"["eq",["mul",["matrix",[1,1],[0,1]],"X"],["matrix",[1,2],[3,4]]]"#, for: #"["matrix-of","X",2,2]"#)
    static let scaled = Asked(#"["eq",["mul","a","X"],0]"#, for: #"["matrix-of","X",1,2]"#)
    /// The case of it with one solution, before another.
    static let scaledIsNone = #""cases":[{"where":[["ne","a",0]],\#(gives(#"["eq","X",["matrix",[0,0]]]"#))},"#
    static let stretches = Asked(
        #"["ge",["div",["add","x",-3],["mul",["add","x",-1],["add","x",-5]]],0]"#, for: #""x""#)
    static let wave = Asked(#"["eq",["div",["sin","x"],"x"],0]"#, for: #""x""#)
    static let product = Asked(#"["eq",["mul","a","x"],"b"]"#, for: #""x""#)
    static let squareRoot = Asked(#"["eq",["sqrt","x"],"a"]"#, for: #""x""#)
    static let integral = Asked(simplify: #"["integral",["exp",["mul","a","x"]],"x"]"#)

    static let numberOfK = #"["mul",["whole-number",1],["constant","pi"]]"#
    static let onTheLine = #"["system",["eq","x",["add",1,["mul",-1,["free",1]]]],["eq","y",["free",1]]]"#
    static let onTheRoot =
        #"["system",["eq","x",["pow",["add",3,["mul",-1,["free",1]]],2]],["eq","y",["free",1]]]"#

    static func one(_ name: String, _ asked: Asked, _ body: String) -> Case {
        Case(name: name, request: asked.encoded, reply: reply(body))
    }

    public static let held: [Case] = [
        one(
            "a pair, or another", pair,
            always(#"["list",["system",["eq","x",1],["eq","y",2]],["system",["eq","x",2],["eq","y",1]]]"#)
        ),
        one(
            "a line of solutions where k is 2, and none elsewhere", line,
            #""cases":[{"where":[["ne","k",2]],"failed":"no-solution"},{"where":[["eq","k",2]],\#(gives(onTheLine))}]"#
        ),
        one(
            "a line of solutions where c is 3",
            Asked(
                #"["system",["eq","y",["add",["mul",2,"x"],"c"]],["eq",["mul",2,"y"],["add",["mul",4,"x"],6]]]"#,
                for: #"["list","x","y"]"#),
            #""cases":[{"where":[["eq","c",3]],"#
                + gives(#"["system",["eq","x",["free",1]],["eq","y",["add",["mul",2,["free",1]],3]]]"#)
                + #"},{"where":[["ne","c",3]],"failed":"no-solution"}]"#
        ),
        one("a number held to one side", root, always(#"["where",\#(onTheRoot),["le",["free",1],3]]"#)),
        one(
            "a number held to two things", root,
            always(#"["where",\#(onTheRoot),["le",["free",1],3],["ne",["free",1],1]]"#)
        ),
        one(
            "two whole numbers",
            Asked(#"["system",["eq",["sin","x"],1],["eq",["cos","y"],0]]"#, for: #"["list","x","y"]"#),
            always(
                #"["system",["eq","x",["add",["div",["constant","pi"],2],["mul",2,["constant","pi"],"#
                    + #"["whole-number",1]]]],"#
                    + #"["eq","y",["add",["div",["constant","pi"],2],["mul",["constant","pi"],["whole-number",2]]]]]"#)
        ),
        one(
            "a case that splits again",
            Asked(
                #"["system",["eq",["add",["mul","a","x"],["mul","b","y"]],1],"#
                    + #"["eq",["add",["mul","b","x"],["mul","a","y"]],1]]"#,
                for: #"["list","x","y"]"#),
            #""cases":[{"where":[["ne","a","b"],["ne","a",["mul",-1,"b"]]],"#
                + gives(#"["system",["eq","x",["div",1,["add","a","b"]]],["eq","y",["div",1,["add","a","b"]]]]"#)
                + #"},{"where":[["eq","a","b"],["ne","b",0]],"#
                + gives(#"["system",["eq","x",["add",["div",1,"b"],["mul",-1,["free",1]]]],["eq","y",["free",1]]]"#)
                + #"},{"where":[["eq","a",["mul",-1,"b"]]],"failed":"no-solution"}]"#
        ),
        one("a matrix", matrix, always(#"["eq","X",["matrix",[-2,-2],[3,4]]]"#)),
        one(
            "a matrix with numbers left free",
            Asked(#"["eq",["mul",["matrix",[1,1],[2,2]],"X"],["matrix",[1],[2]]]"#, for: #"["matrix-of","X",2,1]"#),
            always(#"["eq","X",["matrix",[["add",1,["mul",-1,["free",1]]]],[["free",1]]]]"#)
        ),
        one("two stretches", stretches, always(#"["list",["le",["lt",1,"x"],3],["gt","x",5]]"#)),
        one(
            "a value or a stretch",
            Asked(#"["ge",["mul",["pow",["add","x",-2],2],["add","x",-5]],0]"#, for: #""x""#),
            always(#"["list",["eq","x",2],["ge","x",5]]"#)
        ),
        one(
            "a stretch at each whole number", Asked(#"["gt",["tan","x"],1]"#, for: #""x""#),
            always(
                #"["lt",["lt",["add",["div",["constant","pi"],4],\#(numberOfK)],"x"],"#
                    + #"["add",["div",["constant","pi"],2],\#(numberOfK)]]"#)
        ),
        one("a whole number but 0", wave, always(#"["where",["eq","x",\#(numberOfK)],["ne",["whole-number",1],0]]"#)),
        one(
            "an integral at all but one value of a letter", integral,
            #""cases":[{"where":[["ne","a",0]],"#
                + gives(#"["div",["exp",["mul","a","x"]],"a"]"#) + #"}],"others":"not-given""#
        ),
        one(
            "only for some values of two letters", product,
            #""cases":[{"where":[["some","a","b"]],\#(gives(#"["eq","x",["div","b","a"]]"#))}],"others":"not-given""#
        ),
        one(
            "not where a root is negative", squareRoot,
            always(#"["eq","x",["pow","a",2]]"#, also: #""not-where-a-root-is-negative""#)
                + #","others":"not-given""#
        ),
        one(
            "not where it divides by 0, for some values of a letter",
            Asked(
                #"["eq",["integral",["pow","t","a"],"t",0,1],["div",["add",1,["mul",-1,["pow","r",2]]],"#
                    + #"["add",1,["mul",-1,"r"]]]]"#, for: #""r""#),
            #""cases":[{"where":[["some","a"]],"#
                + gives(
                    #"["eq","r",["mul",-1,["div","a",["add","a",1]]]]"#, also: #""not-where-it-divides-by-zero""#)
                + #"}],"others":"not-given""#
        ),
        one(
            "no value where a is 0", Asked(#"["eq",["div","x","a"],1]"#, for: #""x""#),
            #""cases":[{"where":[["ne","a",0]],\#(gives(#"["eq","x","a"]"#))},"#
                + #"{"where":[["eq","a",0]],"failed":"not-defined"}]"#
        ),
        one(
            "the real solutions of one case", Asked(#"["eq",["pow",2,"x"],"a"]"#, for: #""x""#),
            #""cases":[{"where":[["gt","a",0]],"#
                + gives(#"["eq","x",["div",["ln","a"],["ln",2]]]"#, also: #""real-solutions-only""#)
                + #"},{"where":[["le","a",0]],"failed":"no-real-solution"}]"#
        ),
        one(
            "a case where any number is one", product,
            #""cases":[{"where":[["ne","a",0]],\#(gives(#"["eq","x",["div","b","a"]]"#))},"#
                + #"{"where":[["eq","a",0],["ne","b",0]],"failed":"no-solution"},"#
                + #"{"where":[["eq","a",0],["eq","b",0]],"failed":"every-number"}]"#
        ),
        one(
            "a case between two values of a letter", Asked(#"["eq",["asin","x"],"a"]"#, for: #""x""#),
            #""cases":[{"where":[["le",["lt",0,"a"],1]],\#(gives(#"["eq","x",["sin","a"]]"#))}],"others":"not-given""#
        ),
        one(
            "every number but 0, of an inequality", Asked(#"["gt",["pow","x",2],0]"#, for: #""x""#),
            always(#"["list",["lt","x",0],["gt","x",0]]"#)
        ),
        one(
            "every number but 0, of an equation", Asked(#"["eq",["div","x","x"],1]"#, for: #""x""#),
            always(#"["eq","x",0]"#, also: #""every-number-except""#)
        ),
        one(
            "every number, of two unknowns",
            Asked(#"["system",["eq","x","x"],["eq","y","y"]]"#, for: #"["list","x","y"]"#),
            #""cases":[{"failed":"every-number"}]"#
        ),
        one(
            "one unknown of a system",
            Asked(#"["system",["eq",["add","x","y"],3],["eq",["add","x",-1],0]]"#, for: #""x""#),
            #""cases":[{"where":[["eq","y",2]],\#(gives(#"["eq","x",1]"#))},"#
                + #"{"where":[["ne","y",2]],"failed":"no-solution"}]"#
        ),
        one(
            "a case where any matrix is one", scaled,
            scaledIsNone
                + #"{"where":[["eq","a",0]],\#(gives(#"["eq","X",["matrix",[["free",1],["free",2]]]]"#))}]"#
        ),
    ]

    static func always(_ form: String, also remarks: String = "") -> String {
        #""cases":[{\#(gives(form, also: remarks))}]"#
    }
}
