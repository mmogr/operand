/// Replies that are none, each one change from an answer.
extension ReplyCases {
    private static let isOne = gives(#"["eq","x",1]"#)
    public static let refused: [Case] = ofCases + ofSolutions + ofNumbers

    private static let ofCases: [Case] = [
        one(
            "a case with no answer", product,
            #""cases":[{"where":[["ne","a",0]]},{"where":[["eq","a",0]],"failed":"no-solution"}]"#
        ),
        one("an empty case", product, #""cases":[{}]"#),
        one("no cases", product, #""cases":[]"#),
        one("two cases with no where", product, #""cases":[{\#(isOne)},{"failed":"no-solution"}]"#),
        one(
            "a case with no where beside another", product,
            #""cases":[{\#(isOne)},{"where":[["eq","a",0]],"failed":"no-solution"}]"#
        ),
        one(
            "one place twice", product,
            #""cases":[{"where":[["ne","a",0]],\#(isOne)},{"where":[["ne","a",0]],"failed":"no-solution"}]"#
        ),
        one(
            "one place twice, said in another order", product,
            #""cases":[{"where":[["eq","a",0],["ne","b",0]],\#(isOne)},"#
                + #"{"where":[["ne","b",0],["eq","a",0]],"failed":"no-solution"}]"#
        ),
        one("one place, and nothing said of the rest", product, #""cases":[{"where":[["ne","a",0]],\#(isOne)}]"#),
        one("some values, and nothing said of the rest", product, #""cases":[{"where":[["some","a"]],\#(isOne)}]"#),
        one("others said in another word", product, #""cases":[{\#(isOne)}],"others":"none""#),
        one("others first", product, #""others":"not-given","cases":[{\#(isOne)}]"#),
        one("an answer and a sentence", product, #""cases":[{\#(isOne),"failed":"no-solution"}]"#),
        one(
            "where after the answer", product,
            #""cases":[{"failed":"no-solution","where":[["ne","a",0]]}],"others":"not-given""#
        ),
        one("a sentence of the engine's in a case", product, #""cases":[{"failed":"too-large"}]"#),
        one("a sentence there is none of in a case", product, #""cases":[{"failed":"planted"}]"#),
        one("no solution as a failure", product, #""failed":"no-solution""#),
        one("no value as a failure", product, #""failed":"not-defined""#),
        one("no solution of an integral", integral, #""cases":[{"failed":"no-solution"}]"#),
        one("no value of an integral, with no where", integral, #""cases":[{"failed":"not-defined"}]"#),
        one("no forms", product, #""cases":[{"checked":"symbolically","forms":[]}]"#),
        one(
            "no word of how it was checked", product,
            #""cases":[{"forms":[{"expression":["eq","x",1],"approximate":false}]}]"#
        ),
        one("a remark on the reply", product, #""cases":[{\#(isOne)}],"remarks":["real-solutions-only"]"#),
        one("a remark that the numbers say", wave, always(#"["eq","x",\#(numberOfK)]"#, also: #""any-whole-number""#)),
        one(
            "a remark that says some values, and nothing said of the rest", squareRoot,
            always(#"["eq","x",["pow","a",2]]"#, also: #""not-where-a-root-is-negative""#)
        ),
        one(
            "where it holds, of the unknown", product,
            #""cases":[{"where":[["ne","x",0]],\#(isOne)}],"others":"not-given""#
        ),
        one(
            "where it holds, of a letter not in it", product,
            #""cases":[{"where":[["ne","c",0]],\#(isOne)}],"others":"not-given""#
        ),
        one(
            "where it holds, of a sum over what is no name", product,
            #""cases":[{"where":[["ne",["sum",1,["add",1,1],1,2],0]],\#(isOne)}],"others":"not-given""#
        ),
        one(
            "what version 5 said", product,
            #""forms":[{"expression":["eq","x",1],"approximate":false}],"checked":"symbolically""#
        ),
    ]

    private static let onePair = #"["system",["eq","x",1],["eq","y",2]]"#

    private static let ofSolutions: [Case] = [
        one("an unknown twice", pair, always(#"["system",["eq","x",1],["eq","x",2]]"#)),
        one("an unknown left out", pair, always(#"["eq","x",1]"#)),
        one("the unknowns in another order", pair, always(#"["system",["eq","y",2],["eq","x",1]]"#)),
        one("a name not asked for", product, always(#"["eq","y",1]"#)),
        one(
            "a name not asked for beside those that are", pair,
            always(#"["system",["eq","x",1],["eq","y",2],["eq","z",3]]"#)
        ),
        one("a system for one unknown", product, always(#"["system",["eq","x",1],["eq","b",2]]"#)),
        one("solutions of which one is of another name", product, always(#"["list",["eq","x",1],["eq","b",2]]"#)),
        one("an unknown given by itself", product, always(#"["eq","x",["add","x",1]]"#)),
        one("an unknown given by another", pair, always(#"["system",["eq","x","y"],["eq","y",2]]"#)),
        one("a value alone", product, always("1")),
        one("a list in a list", product, always(#"["list",["eq","x",1],["list",["eq","x",2],["eq","x",3]]]"#)),
        one("unknowns side by side in a tuple", pair, always(#"["tuple",["eq","x",1],["eq","y",2]]"#)),
        one("a list as a value", product, always(#"["eq","x",["list",1,2]]"#)),
        one("a matrix as the value of a name", product, always(#"["eq","x",["matrix",[1]]]"#)),
        one("a matrix of another size", matrix, always(#"["eq","X",["matrix",[1],[2]]]"#)),
        one("a value for a matrix", matrix, always(#"["eq","X",1]"#)),
        one(
            "every number, of a matrix", scaled,
            scaledIsNone + #"{"where":[["eq","a",0]],"failed":"every-number"}]"#
        ),
        one("a stretch with the unknown last", stretches, always(#"["lt",5,"x"]"#)),
        one("a stretch from its greatest down", stretches, always(#"["gt",["ge",3,"x"],1]"#)),
        one("a stretch with the unknown at an end", stretches, always(#"["lt",["lt","x",1],3]"#)),
        one("one solution twice", stretches, always(#"["list",["eq","x",1],["eq","x",2],["eq","x",1]]"#)),
        one("one stretch twice", stretches, always(#"["list",["gt","x",1],["gt","x",1]]"#)),
        one("one pair twice", pair, always(#"["list",\#(onePair),\#(onePair)]"#)),
        one("a stretch to infinity", stretches, always(#"["lt",["lt",3,"x"],["constant","infinity"]]"#)),
        one("a stretch from minus infinity", stretches, always(#"["gt","x",["mul",-1,["constant","infinity"]]]"#)),
        one("a stretch to a relation", stretches, always(#"["lt","x",["ne",1,2]]"#)),
        one("a stretch from a relation", stretches, always(#"["lt",["lt",["ne",1,2],"x"],3]"#)),
        one("a stretch of a system", pair, always(#"["system",["eq","x",1],["gt","y",2]]"#)),
        one("all but one value, by not equal", stretches, always(#"["ne","x",0]"#)),
    ]

    private static let ofNumbers: [Case] = [
        one("a free number that starts at 2", line, whereKIs2(onTheLine.replacing("1]", with: "2]"))),
        one(
            "the second whole number before the first", pair,
            always(#"["system",["eq","x",["mul",2,["whole-number",2]]],["eq","y",["whole-number",1]]]"#)
        ),
        one("a free number 0", line, whereKIs2(#"["system",["eq","x",["add",1,["free",0]]],["eq","y",["free",0]]]"#)),
        one(
            "a free number by a letter", line,
            whereKIs2(#"["system",["eq","x",["add",1,["free","t"]]],["eq","y",["free","t"]]]"#)
        ),
        one("any number at all, by a free number", product, always(#"["eq","x",["free",1]]"#)),
        one(
            "any numbers at all, by free numbers", pair,
            always(#"["system",["eq","x",["free",1]],["eq","y",["free",2]]]"#)
        ),
        one("a stretch by a free number", stretches, always(#"["where",["eq","x",["free",1]],["gt",["free",1],5]]"#)),
        one("something said of a number not in it", root, always(#"["where",\#(onTheRoot),["le",["free",2],3]]"#)),
        one("something said of a letter beside a solution", root, always(#"["where",\#(onTheRoot),["ne","a",3]]"#)),
        one("a number that is one value", root, always(#"["where",\#(onTheRoot),["eq",["free",1],3]]"#)),
        one(
            "one thing said twice of a number", root,
            always(#"["where",\#(onTheRoot),["le",["free",1],3],["le",["free",1],3]]"#)
        ),
        one(
            "what a number is held to, in another order", root,
            always(#"["where",\#(onTheRoot),["ne",["free",1],1],["le",["free",1],3]]"#)
        ),
        one("a number held to one side, first", root, always(#"["where",\#(onTheRoot),["ge",3,["free",1]]]"#)),
        one(
            "two bounds of a number that make a chain", root,
            always(#"["where",\#(onTheRoot),["gt",["free",1],1],["le",["free",1],3]]"#)
        ),
        one(
            "a bound with no number of the solution in it", root,
            always(#"["where",\#(onTheRoot),["le",["lt","a","b"],["free",1]]]"#)
        ),
        one(
            "what a number is held to, around a list", wave,
            always(#"["where",["list",["eq","x",\#(numberOfK)],["eq","x",1]],["ne",["whole-number",1],0]]"#)
        ),
        one(
            "what a number is held to, twice over", root,
            always(#"["where",["where",\#(onTheRoot),["le",["free",1],3]],["ne",["free",1],1]]"#)
        ),
        one(
            "where a case holds, of a free number", line,
            #""cases":[{"where":[["gt",["free",1],"k"]],\#(gives(onTheLine))}],"others":"not-given""#
        ),
        one(
            "the constant for any whole number", wave,
            always(#"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#)
        ),
        one("a free number in an integral", integral, always(#"["add",["exp","x"],["free",1]]"#)),
        one("a system of an integral", integral, always(#"["system",["eq","a",1],["eq","x",2]]"#)),
        one("what is asked for in an answer", matrix, always(#"["eq","X",["matrix-of","X",2,2]]"#)),
    ]

    private static func whereKIs2(_ form: String) -> String {
        #""cases":[{"where":[["eq","k",2]],\#(gives(form))},{"where":[["ne","k",2]],"failed":"no-solution"}]"#
    }
}
