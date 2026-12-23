import Testing

@testable import ExpressionCore

/// How a name before brackets is read with the definitions above the line,
/// and which runs of a line with a call are selected as units. The rows
/// that need no line above are in `fixtures/reading.tsv`.
struct CallReadingTests {
    static let names: [Name: NameMeaning] = [
        Name("f")!: .function(parameters: 1), Name("g")!: .function(parameters: 2), Name("a")!: .value,
        Name("k")!: .value,
    ]

    /// Calls inside calls as deep as a tree may nest: f(f(…)), g(x, g(x, …)),
    /// f(f(…)²)² and f(x)^f(x)^….
    static func nested() throws -> [String: ExpressionTree] {
        let ids = IdentitySource()
        func node(_ kind: NodeKind) throws -> Node { Node(id: try ids.make(), kind: kind) }
        func name(_ text: String) throws -> Node { try node(.name(Name(text)!)) }
        func tree(levels: Int, _ call: ([Node]) throws -> [Node]) throws -> ExpressionTree {
            var row = [try name("x")]
            for _ in 0..<levels { row = try call(row) }
            return try ExpressionTree(root: Slot(row))
        }
        let deepest = ExpressionTree.maximumDepth
        return [
            "one": try tree(levels: deepest) { [try name("f"), try node(.brackets(Slot($0)))] },
            "two": try tree(levels: deepest) {
                [try name("g"), try node(.brackets(Slot([try name("x"), try node(.comma)] + $0)))]
            },
            "powers": try tree(levels: deepest / 2) {
                let brackets = Slot([try node(.brackets(Slot($0)))])
                return [try name("f"), try node(.power(base: brackets, exponent: Slot([try node(.digit(Digit(2)!))])))]
            },
            "exponents": try tree(levels: deepest - 1) {
                let brackets = Slot([try node(.brackets(Slot([try name("x")])))])
                return [try name("f"), try node(.power(base: brackets, exponent: Slot($0)))]
            },
        ]
    }

    private func outcome(_ row: String) throws -> String {
        let tree = try TreeNotation.tree(row)
        do {
            return TreeNotation.text(
                try ExpressionTree(writing: try tree.read(with: Self.names), ids: IdentitySource()))
        } catch let refusal as ReadingRefusal {
            return "\(refusal.reason.rawValue) " + TreeNotation.text(tree, selection: refusal.place)
        }
    }

    @Test(arguments: [
        ("f@br(2)", "@f(2)"), ("2f@br(x)y", "2@f(x)y"), ("f@br(f@br(2))", "@f(@f(2))"), ("-f@br(2)", "-@f(2)"),
        ("f@pow(@br(2);2)", "@pow(@f(2);2)"), ("g@pow(@br(1,2);2)", "@pow(@g(1,2);2)"), ("f@br(2)!", "@f(2)!"),
        ("a@br(b+1)", "a*@br(b+1)"), ("xf@br(2)", "x@f(2)"), ("f@br(2)@br(3)", "@f(2)*3"),
        ("@sum(k;1;3;f@br(k))", "@sum(k;1;3;@f(k))"), ("@diff(f;2f)", "@diff(f;2f)"),
        ("h@br(k):=k!", "@h(k):=k!"), ("h@br(f):=f+1", "@h(f):=f+1"), ("h@br(a):=a@br(a+1)", "@h(a):=a*@br(a+1)"),
        ("h@br(a):=a@pow(@br(a+1);2)", "@h(a):=a*@pow(a+1;2)"),
        ("@sum(k;1;3;k@br(2))+k@br(2)", "@sum(k;1;3;k*2)+k*2"), ("@int(0;1;k@br(k);k)", "@int(0;1;kk;k)"),
        ("@sum(f;1;f@br(3);f)", "@sum(f;1;@f(3);f)"),
        ("h@br(b):=@sum(k;1;b@br(2);f@br(k))", "@h(b):=@sum(k;1;b*2;@f(k))"), ("f:=2", "f:=2"),
        ("f@br(2)=a", "@f(2)=a"),
    ])
    func aRowReadsAs(_ row: String, _ written: String) throws {
        #expect(try outcome(row) == written)
    }

    @Test(arguments: [
        ("b@br(2)", "nameBeforeBrackets b{@br(2)}"), ("f+1", "functionWithoutArguments {f}+1"),
        ("f@br(1,2)", "wrongArgumentCount f{@br(1,2)}"), ("g@br(1)", "wrongArgumentCount g{@br(1)}"),
        ("a@br(1,2)", "valueBeforeArguments a{@br(1,2)}"), ("f@pow(2;2)", "functionWithoutArguments {f}@pow(2;2)"),
        ("f@pow(@pow(@br(2);3);2)", "powerInsideACall f{@pow(@pow(@br(2);3);2)}"),
        ("1/2f@br(2)", "impliedProductAfterDivide 1/2{f}@br(2)"), ("f2", "functionWithoutArguments {f}2"),
        ("@sum(f;1;3;@f(2))", "variableSpeltAsAFunction @sum(f;1;3;{@f(2)})"),
        ("@sum(f;1;3;f@br(1,2))", "valueBeforeArguments @sum(f;1;3;f{@br(1,2)})"),
        ("@sum(f;1;3;f@br(2))", "variableSpeltAsAFunction @sum(f;1;3;f{@br(2)})"),
        ("h@br(f):=f@br(2)", "variableSpeltAsAFunction h@br(f):=f{@br(2)}"),
        ("h@br(f):=f@pow(@br(2);2)", "variableSpeltAsAFunction h@br(f):=f{@pow(@br(2);2)}"),
        ("h@br(f):=@sqrt(f@br(2))", "variableSpeltAsAFunction h@br(f):=@sqrt(f{@br(2)})"),
        ("f@br(x=1)", "relationInsideASlot f@br(x{=}1)"), ("g@br(1,x=2)", "relationInsideASlot g@br(1,x{=}2)"),
        ("@sum(f;1;3;f)+f", "functionWithoutArguments @sum(f;1;3;f)+{f}"),
        ("@sum(b;1;3;b@br(2))+b@br(2)", "nameBeforeBrackets @sum(b;1;3;b@br(2))+b{@br(2)}"),
    ])
    func aRowIsRefusedWhere(_ row: String, _ refused: String) throws {
        #expect(try outcome(row) == refused)
    }

    /// The levels from the run marked, each with its name and meaning.
    private func levels(_ row: String) throws -> [String] {
        let (tree, selection) = try TreeNotation.selection(row)
        return try tree.path(from: selection, with: Self.names).map { level in
            let meaning = try level.meaning.map {
                TreeNotation.text(try ExpressionTree(writing: $0, ids: IdentitySource()))
            }
            return "\(TreeNotation.text(tree, selection: level.selection)) \(level.name) \(meaning ?? "none")"
        }
    }

    @Test func aCallIsALevelAndItsBracketsArePartOfIt() throws {
        #expect(
            try levels("{f}@br(2)!+1") == [
                "{f}@br(2)!+1 name none", "{f@br(2)}!+1 f @f(2)", "{f@br(2)!}+1 factorial @f(2)!",
                "{f@br(2)!+1} line @f(2)!+1",
            ])
        #expect(
            try levels("f@br({2})+1") == [
                "f@br({2})+1 number 2", "f{@br(2)}+1 brackets 2", "{f@br(2)}+1 f @f(2)", "{f@br(2)+1} line @f(2)+1",
            ])
        #expect(try levels("{f@br(2)}+1").first == "{f@br(2)}+1 f @f(2)")
    }

    @Test func theBracketsOfAPowerOfACallAreNoPartOfTheLine() throws {
        #expect(
            try levels("f{@pow(@br(2);2)}+1") == [
                "f{@pow(@br(2);2)}+1 power none", "{f@pow(@br(2);2)}+1 power @pow(@f(2);2)",
                "{f@pow(@br(2);2)+1} line @pow(@f(2);2)+1",
            ])
        #expect(try levels("g{@br(1,2)}").first == "g{@br(1,2)} brackets none")
        #expect(try levels("a{@br(2)}").first == "a{@br(2)} brackets 2")
    }

    @Test func aLineWithACallIsSpokenPartByPart() throws {
        #expect(try TreeNotation.tree("f@br(2)").spokenForm() == "f open bracket 2 close bracket")
    }

    @Test func wideningGoesThroughTheCall() throws {
        let (tree, name) = try TreeNotation.selection("2{f}@br(2)")
        let call = tree.widening(name, with: Self.names)
        #expect(TreeNotation.text(tree, selection: call) == "2{f@br(2)}")
        #expect(TreeNotation.text(tree, selection: tree.widening(name)) == "{2f@br(2)}")
    }
}
