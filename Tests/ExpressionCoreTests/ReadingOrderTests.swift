import Testing

@testable import ExpressionCore

/// Every place of a tree of each kind, in reading order: the order the cursor
/// visits them moving right.
struct ReadingOrderTests {
    /// Each tree's places, written as the tree with the cursor at each.
    static let walks: [[String]] = [
        ["|"],
        ["|7.x", "7|.x", "7.|x", "7.x|"],
        ["|1+x", "1|+x", "1+|x", "1+x|"],
        ["|π,ℯ!", "π|,ℯ!", "π,|ℯ!", "π,ℯ|!", "π,ℯ!|"],
        ["|-x=y", "-|x=y", "-x|=y", "-x=|y", "-x=y|"],
        ["|a:=2*3/4", "a|:=2*3/4", "a:=|2*3/4", "a:=2|*3/4", "a:=2*|3/4", "a:=2*3|/4", "a:=2*3/|4", "a:=2*3/4|"],
        ["|@frac(1;2)", "@frac(|1;2)", "@frac(1|;2)", "@frac(1;|2)", "@frac(1;2|)", "@frac(1;2)|"],
        ["|@frac(;)", "@frac(|;)", "@frac(;|)", "@frac(;)|"],
        ["|@pow(x;2)", "@pow(|x;2)", "@pow(x|;2)", "@pow(x;|2)", "@pow(x;2|)", "@pow(x;2)|"],
        ["|@sqrt(x)", "@sqrt(|x)", "@sqrt(x|)", "@sqrt(x)|"],
        ["|@root(3;x)", "@root(|3;x)", "@root(3|;x)", "@root(3;|x)", "@root(3;x|)", "@root(3;x)|"],
        ["|@root(;x)", "@root(|;x)", "@root(;|x)", "@root(;x|)", "@root(;x)|"],
        ["|@sin(x)", "@sin(|x)", "@sin(x|)", "@sin(x)|"],
        ["|@abs(x)", "@abs(|x)", "@abs(x|)", "@abs(x)|"],
        ["|@br()", "@br(|)", "@br()|"],
        [
            "|@int(0;1;x;x)", "@int(|0;1;x;x)", "@int(0|;1;x;x)", "@int(0;|1;x;x)", "@int(0;1|;x;x)",
            "@int(0;1;|x;x)", "@int(0;1;x|;x)", "@int(0;1;x;|x)", "@int(0;1;x;x|)", "@int(0;1;x;x)|",
        ],
        ["|@int(x;x)", "@int(|x;x)", "@int(x|;x)", "@int(x;|x)", "@int(x;x|)", "@int(x;x)|"],
        [
            "|@sum(k;1;n;k)", "@sum(|k;1;n;k)", "@sum(k|;1;n;k)", "@sum(k;|1;n;k)", "@sum(k;1|;n;k)",
            "@sum(k;1;|n;k)", "@sum(k;1;n|;k)", "@sum(k;1;n;|k)", "@sum(k;1;n;k|)", "@sum(k;1;n;k)|",
        ],
        [
            "|@prod(k;;;)", "@prod(|k;;;)", "@prod(k|;;;)", "@prod(k;|;;)", "@prod(k;;|;)", "@prod(k;;;|)",
            "@prod(k;;;)|",
        ],
        [
            "|@lim(x;0;x)", "@lim(|x;0;x)", "@lim(x|;0;x)", "@lim(x;|0;x)", "@lim(x;0|;x)", "@lim(x;0;|x)",
            "@lim(x;0;x|)", "@lim(x;0;x)|",
        ],
        ["|@diff(x;y)", "@diff(|x;y)", "@diff(x|;y)", "@diff(x;|y)", "@diff(x;y|)", "@diff(x;y)|"],
        [
            "|@frac(@sqrt();@pow(;))", "@frac(|@sqrt();@pow(;))", "@frac(@sqrt(|);@pow(;))",
            "@frac(@sqrt()|;@pow(;))", "@frac(@sqrt();|@pow(;))", "@frac(@sqrt();@pow(|;))",
            "@frac(@sqrt();@pow(;|))", "@frac(@sqrt();@pow(;)|)", "@frac(@sqrt();@pow(;))|",
        ],
    ]

    @Test func eachKindIsWalkedInReadingOrder() throws {
        for walk in Self.walks {
            let tree = try TreeNotation.tree(walk[0].replacing("|", with: ""))
            #expect(tree.places.map { TreeNotation.text(tree, cursor: $0) } == walk, "\(walk[0])")
        }
    }

    @Test func movingRightFromTheFirstPlaceVisitsThemInOrder() throws {
        for walk in Self.walks {
            let (tree, start) = try TreeNotation.place(walk[0])
            var cursor = start
            var visited = [TreeNotation.text(tree, cursor: cursor)]
            while let next = tree.moving(cursor, .right), next != cursor {
                cursor = next
                visited.append(TreeNotation.text(tree, cursor: cursor))
            }
            #expect(visited == walk, "\(walk[0])")
        }
    }
}
