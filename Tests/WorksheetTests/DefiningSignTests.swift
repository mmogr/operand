import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// `f(x) = x²` defines f where no other line of the section does, and is an
/// equation where one does. Each line is typed key by key, each key an edit
/// (`Worksheet.pressing(_:at:)`), and `:` is the key `:=`.
struct DefiningSignTests {
    /// What a line is, or the sentence it says.
    enum Reading: Equatable {
        case defines, equation, inequality, other
        case says(String)

        init(_ line: Line) {
            if case .refused(let error) = line.state {
                self = .says(error.sentence)
                return
            }
            switch try? line.expression.read(with: line.names) {
            case .operation(.define, _): self = .defines
            case .operation(.equation, _): self = .equation
            case .some(let read): self = read.isInequality ? .inequality : .other
            case nil: self = .says("nothing of why it does not read")
            }
        }
    }

    private static let before = Reading.says(
        "This name before brackets could be a function or a product. Put × between them, or define it above.")
    private static let wrongCount = Reading.says(
        "This function is given more or fewer values than its definition takes.")
    private static let emptyBox = Reading.says("A box here is empty.")
    private static let oneRelation = Reading.says(
        "A line or a row holds one sign such as = or <, or two of <, ≤, > and ≥ that point the same way.")
    private static let gone = Reading.says(
        "No line above defines f. To define it here, delete the = and type it again.")
    private static let twice = Reading.says(
        "The name f is defined already in this section. To make this an equation, delete the = and type it again.")
    private static let below = Reading.says("f is defined on a line below this one.")

    static func readings(_ worksheet: Worksheet) async -> [Reading] {
        await worksheet.settled.lines.map(Reading.init)
    }

    /// Every shape of left side, with f not defined and with `f(x) := x²` above.
    @Test(arguments: [
        ("f(x)=x^2", Reading.defines, Reading.equation), ("f(x)=4", .defines, .equation),
        ("f(x)=0", .defines, .equation), ("f(x)=y", .defines, .equation),
        ("f(x,y)=x+y", .defines, wrongCount),
        ("f(x)=f(x)+1", .says("The name f is defined in terms of itself."), .equation),
        ("f(2)=4", before, .equation), ("f(x+1)=4", before, .equation), ("f(2x)=4", before, .equation),
        ("2f(x)=8", before, .equation), ("f(x)^2>=16", before, .equation), ("f(x)+1=5", before, .equation),
        ("f(x,x)=x", .says("This definition names the same parameter twice."), wrongCount),
        (
            "f(xy)=4", .says("A definition starts with a name, or a name and its parameters, as f(x)."),
            .equation
        ),
        ("f()=4", emptyBox, emptyBox),
        (
            "f=x^2", .equation,
            .says("This name is a function, so brackets with what it is given go after it.")
        ),
        ("y=f(x)", before, .equation), ("x^2>=f(x)", before, .equation), ("4=f(x)", before, .equation),
        ("f(x)=4=y", oneRelation, oneRelation),
        ("f(x)<4", .says("No line above defines f."), .inequality),
        ("∂x>f(x)>=4", before, .equation),
        ("x(x+1)=6", before, before), ("a(x)=6", .defines, .defines), ("x(y)=6", .defines, .defines),
        ("$x>=1", .equation, .equation),
        ("ℯ(x)=4", .equation, .equation), ("π(x)=4", .equation, .equation), ("ⅈ(x)=4", .equation, .equation),
        ("e(x)=4", .defines, .defines), ("i(x)=4", .defines, .defines),
        ("(f(x)=x^2>,2)", before, .other),
        ("a=5", .equation, .equation), ("x=5", .equation, .equation), ("y=x^2", .equation, .equation),
    ])
    func eachShapeOfLeftSide(_ keys: String, _ alone: Reading, _ defined: Reading) async throws {
        #expect(await Self.readings(try Worksheet().pressing([keys])) == [alone], "\(keys)")
        #expect(
            await Self.readings(try Worksheet().pressing(["f(x):x^2", keys])) == [.defines, defined],
            "\(keys) below f(x) := x²")
    }

    @Test func anEquationOfAFunctionOfTwoNamesIsOneBelowItsDefinition() async throws {
        #expect(await Self.readings(try Worksheet().pressing(["f(x,y)=xy", "f(x,y)=x+y"])) == [.defines, .equation])
    }

    /// A name that a line, or its slider, gives a value multiplies, and has no
    /// second meaning.
    @Test func aNameWithAValueIsNotDefinedAsAFunction() async throws {
        let worksheet = try Worksheet().pressing(["a:3", "a(x)=6"])
        #expect(await Self.readings(worksheet) == [.defines, .equation])
        #expect(try worksheet.lines[1].reading == Typed.structure(#"["eq",["mul",3,"x"],6]"#))
    }

    /// The template a call is written with is `f(x)` too, and one of a
    /// function the engine has is not.
    @Test func theTemplateACallIsWrittenWithIsAHeadToo() throws {
        for (written, defines) in [(#"["eq",["f","x"],4]"#, true), (#"["eq",["sin","x"],1]"#, false)] {
            let tree = try Typed.tree(written)
            let worksheet = try Worksheet().pressing([""])
            let edited = try worksheet.applying(.editLine(worksheet.lines[0].id, tree))
            #expect(tree.functionHead != nil)
            #expect(edited.lines[0].expression.root.nodes.map(\.id) == tree.root.nodes.map(\.id))
            #expect((edited.lines[0].expression.root.nodes[1].kind == .defines) == defines, "\(written)")
        }
    }

    @Test func theLinesBelowCallAFunctionDefinedByEquals() async throws {
        let worksheet = await (try Worksheet().pressing(["f(x)=x^2", "f(3)", "f(x)=4"])).settled
        #expect(worksheet.lines[0].expression == (try Keyed.tree("f(x):x^2")))
        #expect(FunctionTests.value(of: worksheet.lines[1].state) == (try Typed.number("9")))
        #expect(try worksheet.lines[2].reading == Typed.structure(#"["eq",["pow","x",2],4]"#))
    }

    @Test func aLineBelowDefinesTheNameAsMuchAsOneAbove() async throws {
        let worksheet = try Worksheet().pressing(["f(x)=x^2"]).pressing(["f(x)=x^3"], at: 0)
        #expect(await Self.readings(worksheet) == [Self.below, .defines])
        let inequality = try Worksheet().pressing(["f(x)=x^2"]).pressing(["f(x)<4"], at: 0)
        #expect(await Self.readings(inequality) == [Self.below, .defines])
        // A value below takes the name too, and a definition part way typed.
        for taken in ["f:3", "f(x):", "f(x):x+"] {
            let typed = try Worksheet().pressing([taken]).pressing(["f(x)=4"], at: 0)
            #expect(await Self.readings(typed)[0] == Self.below, "\(taken)")
        }
    }

    @Test func aNewSectionDefinesTheNameAfresh() async throws {
        let worksheet = try Worksheet().pressing(["f(x)=x^2", "f(x)=4", "f(x)=x"])
        let divided = try worksheet.applying(.divideSection(before: worksheet.lines[2].id))
        #expect(await Self.readings(divided) == [.defines, .equation, Self.gone])
        #expect(await Self.readings(try divided.pressing(["f(x)=x"])) == [.defines, .equation, Self.below, .defines])
    }

    /// Typing the sign again, or anything left of it, settles it, and nothing
    /// right of it does.
    @Test func theSignIsSettledAsItOrWhatStandsLeftOfItIsEditedAndNotOtherwise() async throws {
        let worksheet = try Worksheet().pressing(["f(x)=x^2", "f(x)=4"])
        let (first, second) = (worksheet.lines[0].id, worksheet.lines[1].id)
        let refused = try worksheet.applying(.removeLine(first))
        #expect(await Self.readings(refused) == [Self.gone])
        #expect(await Self.readings(try refused.pressing("0+x", on: second)) == [Self.gone])
        #expect(await Self.readings(try refused.pressing("~~", on: second))[0] != .defines)
        let sign = Cursor(slot: .root, offset: 3)
        #expect(await Self.readings(try refused.pressing("~=", on: second, from: sign)) == [.defines])
        #expect(
            await Self.readings(try refused.pressing("~g", on: second, from: Cursor(slot: .root, offset: 1))) == [
                .defines
            ])
        // The definition's sign typed again is the definition's still.
        #expect(await Self.readings(try worksheet.pressing("~=", on: first, from: sign)) == [.defines, .equation])
        // `f(x)` into `f(2)` and back.
        let brackets = worksheet.lines[0].expression.root.nodes[1].id
        let inside = Cursor(slot: .slot(.contents, template: brackets), offset: 1)
        let called = try worksheet.pressing("~2", on: first, from: inside)
        #expect(await Self.readings(called) == [Self.before, Self.gone])
        #expect(called.lines[0].expression.root.nodes[2].kind == .equals)
        #expect(await Self.readings(try called.pressing("~x", on: first, from: inside)) == [.defines, .equation])
    }

    /// The key `:=` is left as typed, where a second definition says so; and
    /// so it is after a name alone, however the name changes.
    @Test func theKeyForADefinitionIsLeftAsTyped() async throws {
        let twice = try Worksheet().pressing(["f(x):x^2", "f(x):4"])
        #expect(await Self.readings(twice) == [.defines, Self.twice])
        let value = try Worksheet().pressing(["a:5"])
        let renamed = try value.pressing("~b", on: value.lines[0].id, from: Cursor(slot: .root, offset: 1))
        #expect(renamed.lines[0].expression.hasSameContent(as: try Keyed.tree("b:5")))
        #expect(
            try Worksheet().pressing(["f(2):4", "$x>:4"]).lines.allSatisfy {
                $0.expression.root.nodes.contains { $0.kind == .defines }
            })
        // With brackets put after the name it is `a(x)`, and is settled as one.
        let after = Cursor(slot: .root, offset: 1)
        let function = try value.pressing("(x)", on: value.lines[0].id, from: after)
        #expect(await Self.readings(function) == [.defines])
        let taken = try value.pressing(["a:3"], at: 0).pressing("(x)", on: value.lines[0].id, from: after)
        #expect(taken.lines[1].expression.hasSameContent(as: try Keyed.tree("a(x)=5")))
        // With its brackets taken away it is no definition of a function.
        let typed = try Worksheet().pressing(["f(x)=4"])
        let bare = try typed.pressing("~~~", on: typed.lines[0].id, from: Cursor(slot: .root, offset: 2))
        #expect(bare.lines[0].expression.hasSameContent(as: try Keyed.tree("f=4")))
    }

    /// A line part way typed is refused, or says what is typed so far, and is
    /// at no key an equation that turns to a definition or the other way.
    @Test func aLinePartWayTypedNeverHasAnotherMeaning() async throws {
        let nothing = Reading.says("This operator has nothing on one side of it.")
        let name = Reading.says("This name is a function, so brackets with what it is given go after it.")
        let keys = "f(x)=x+1"
        for (above, expected) in [
            ([], [.other, Self.before, Self.before, Self.before, nothing, .defines, nothing, .defines]),
            (["f(x)=x^2"], [name, Self.emptyBox, .other, .other, nothing, .equation, nothing, .equation]),
        ] as [([String], [Reading])] {
            let worksheet = try Worksheet().pressing(above)
            var seen: [Reading] = []
            for count in 1...keys.count {
                seen.append(
                    try #require(await Self.readings(try worksheet.pressing([String(keys.prefix(count))])).last))
            }
            #expect(seen == expected, "\(above)")
        }
    }
}
