import Testing

@testable import ExpressionCore

/// Widening a selection, and the path of levels from a selection or a
/// cursor to the line's own row, with the name of each level.
struct SelectionTests {
    /// The path from the cursor `text` marks, each level as the tree with
    /// the level marked `{` and `}`, and its name.
    private func path(_ text: String) throws -> [String] {
        let (tree, cursor) = try TreeNotation.place(text)
        return tree.path(from: cursor).map { "\(TreeNotation.text(tree, selection: $0.selection)) \($0.name)" }
    }

    @Test func fromXInAnIntegralOfAFractionWideningGivesXThenTheNumeratorThenTheFractionThenTheIntegral() throws {
        #expect(
            try path("@int(0;1;@frac(x|+1;2);x)") == [
                "@int(0;1;@frac({x}+1;2);x) name", "@int(0;1;@frac({x+1};2);x) numerator",
                "@int(0;1;{@frac(x+1;2)};x) fraction", "{@int(0;1;@frac(x+1;2);x)} integral",
            ])
    }

    @Test func aTermAndASideAreLevelsAndATermTakesNoOperatorBeforeIt() throws {
        #expect(try path("2x-3y|=8") == ["2x-3{y}=8 name", "2x-{3y}=8 term", "{2x-3y}=8 left side", "{2x-3y=8} line"])
        #expect(try path("2x-3y=8|") == ["2x-3y={8} number", "{2x-3y=8} line"])
        #expect(try path("2x|=8") == ["2{x}=8 name", "{2x}=8 left side", "{2x=8} line"])
        #expect(try path("-3|+x") == ["-{3}+x number", "{-3}+x term", "{-3+x} line"])
        #expect(try path("2+-x|") == ["2+-{x} name", "2+{-x} term", "{2+-x} line"])
        #expect(try path("a:=b|+1") == ["a:={b}+1 name", "a:={b+1} right side", "{a:=b+1} line"])
        let signs = [
            ("<", "is less than"), (">", "is greater than"), ("≤", "is less than or equal to"),
            ("≥", "is greater than or equal to"),
        ]
        for (sign, name) in signs {
            #expect(try path("2x|\(sign)8") == ["2{x}\(sign)8 name", "{2x}\(sign)8 left side", "{2x\(sign)8} line"])
            #expect(try path("x\(sign)|8") == ["x{\(sign)}8 \(name)", "{x\(sign)8} line"])
        }
    }

    @Test func aNumberWithItsDegreeMarkIsALevel() throws {
        #expect(
            try path("2*30|°+1") == [
                "2*3{0}°+1 digit", "2*{30}°+1 number", "2*{30°}+1 angle", "{2*30°}+1 term", "{2*30°+1} line",
            ])
        #expect(try path("30|°!") == ["3{0}°! digit", "{30}°! number", "{30°}! angle", "{30°!} factorial"])
        #expect(try path("30°|!") == ["30{°}! degree mark", "{30°!} line"])
        #expect(try path("30|°-1") == ["3{0}°-1 digit", "{30}°-1 number", "{30°}-1 angle", "{30°-1} line"])
    }

    @Test func aNumberAndAnOperandWithItsFactorialMarksAreLevels() throws {
        #expect(try path("12|3+x") == ["1{2}3+x digit", "{123}+x number", "{123+x} line"])
        #expect(try path("3x|!+1") == ["3{x}!+1 name", "3{x!}+1 factorial", "{3x!}+1 term", "{3x!+1} line"])
        #expect(try path("3x!|+1") == ["3x{!}+1 factorial mark", "{3x!}+1 term", "{3x!+1} line"])
        #expect(try path("x!|!") == ["x{!}! factorial mark", "{x!!} line"])
        let (tree, product) = try TreeNotation.selection("{3x}!+1")
        #expect(tree.path(from: product).map(\.name) == ["selection", "term", "line"])
    }

    @Test func anItemBetweenCommasIsALevel() throws {
        #expect(
            try path("@br(x+1|,y)") == [
                "@br(x+{1},y) number", "@br({x+1},y) item", "@br({x+1,y}) contents", "{@br(x+1,y)} brackets",
            ])
        #expect(try path("@f(a,b|)") == ["@f(a,{b}) name", "@f({a,b}) argument", "{@f(a,b)} f"])
    }

    @Test func anEmptySlotIsItsOwnLevelAndTheLineIsTheLast() throws {
        #expect(try path("@frac(|;2)") == ["@frac({};2) numerator", "{@frac(;2)} fraction"])
        #expect(try path("|") == ["{} line"])
        let (tree, selection) = try TreeNotation.selection("{x+}1")
        #expect(tree.path(from: selection).map(\.name) == ["selection", "line"])
        let line = Selection(slot: .root, range: 0..<3)
        #expect(tree.widening(line) == line)
        let outside = Selection(slot: .root, range: 2..<5)
        #expect(tree.widening(outside) == outside && tree.path(from: outside).isEmpty)
    }

    @Test func everyLevelHoldsTheOneBeforeItAndTheLastIsTheLine() throws {
        for seed in UInt64(1)...40 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            for cursor in tree.places {
                let path = tree.path(from: cursor)
                let last = try #require(path.last)
                #expect(last.selection == Selection(slot: .root, range: 0..<tree.root.nodes.count), "seed \(seed)")
                #expect(tree.widening(last.selection) == last.selection)
                for (narrow, wide) in zip(path, path.dropFirst()) {
                    #expect(tree.widening(narrow.selection) == wide.selection, "seed \(seed)")
                    #expect(holds(wide.selection, narrow.selection, in: tree), "seed \(seed)")
                }
            }
        }
    }

    /// Whether `wide` holds more than `narrow`: a longer run around it in its
    /// own row, or a run holding the template `narrow` is inside.
    private func holds(_ wide: Selection, _ narrow: Selection, in tree: ExpressionTree) -> Bool {
        if wide.slot == narrow.slot {
            return wide.range.count > narrow.range.count && wide.range.lowerBound <= narrow.range.lowerBound
                && wide.range.upperBound >= narrow.range.upperBound
        }
        var reference = narrow.slot
        while case .slot(_, let id) = reference, let place = tree.location(of: id) {
            if place.slot == wide.slot { return wide.range.contains(place.offset) }
            reference = place.slot
        }
        return false
    }
}

/// Deleting a selected term, and what each level means.
struct SelectionLevelTests {
    @Test func deletingATermTakesTheOperatorThatJoinsIt() throws {
        let cases = [
            ("2x-{3y}=8", "2x|=8"), ("@pow(x;2)-{5x}+6=0", "@pow(x;2)|+6=0"), ("{-3}+x", "|x"),
            ("y={-2x}+1", "y=|1"), ("a+{b/c}", "a|"), ("{3}-x", "|-x"), ("{x}--3", "|3"), ("2+{-3}", "2|"),
            ("{x}+@frac(1;2)", "|@frac(1;2)"),
            ("@frac({x}+1;2)", "@frac(|1;2)"), ("2{x}+1", "2|+1"), ("{x+}1", "|1"),
        ]
        for (before, after) in cases {
            let (tree, selection) = try TreeNotation.selection(before)
            let edited = try tree.applying(.backspace, over: selection, ids: IdentitySource(after: tree))
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == after, "\(before)")
        }
    }

    /// Every level, in the paths from every node of the tree, that is one of
    /// `names` in its row, named so or not.
    private func levels(_ names: Set<String>, of tree: ExpressionTree) -> [SelectionLevel] {
        var units: Set<Selection> = []
        var levels: [SelectionLevel] = []
        tree.root.walk(in: .root) { _, reference, offset in
            let row = tree.slot(reference)?.nodes ?? []
            let run = offset..<offset + 1
            for (range, name) in RowLevels(nodes: row, role: nil).levels(around: run)
            where names.contains(name) {
                units.insert(Selection(slot: reference, range: range))
            }
            levels += tree.path(from: Selection(slot: reference, range: run))
        }
        return Array(Set(levels.filter { units.contains($0.selection) }))
    }

    @Test func deletingAnyTermOfARowThatReadsLeavesARowThatReads() throws {
        var deleted = 0
        for row in try ReadingTests.cases() where row.expected.first != "r" {
            let tree = try TreeNotation.tree(row.row)
            for term in levels(["term"], of: tree).map(\.selection) {
                let edited = try tree.applying(.backspace, over: term, ids: IdentitySource(after: tree))
                let slot = try #require(edited.tree.slot(term.slot))
                #expect(slot.nodes.isEmpty || (try? edited.tree.read()) != nil, "\(row.row) \(term)")
                deleted += 1
            }
        }
        #expect(deleted > 100)
    }

    @Test func aTermOrASideMeansThePartOfTheLinesReadingItIs() throws {
        var checked = 0
        for row in try ReadingTests.cases() where row.expected.first != "r" {
            let tree = try TreeNotation.tree(row.row)
            let line = try tree.read()
            for level in levels(["term", "left side", "right side"], of: tree) {
                let meaning = try #require(level.meaning, "\(row.row) \(level)")
                #expect(line.holds(meaning), "\(row.row) \(level)")
                checked += 1
            }
        }
        #expect(checked > 100)
        for row in try ReadingTests.cases() where row.expected.first != "r" {
            let tree = try TreeNotation.tree(row.row)
            let line = try tree.read()
            let named = levels(["number", "factorial", "item", "argument"], of: tree)
            for level in named + tree.places.flatMap({ tree.path(from: $0) }) {
                if let meaning = level.meaning { #expect(line.holds(meaning), "\(row.row) \(level)") }
            }
        }
        let (subtraction, three) = try TreeNotation.selection("x-{3}")
        #expect(subtraction.path(from: three).first?.meaning == .whole(WholeNumber(digits: "3", isNegative: true)!))
        let (product, factor) = try TreeNotation.selection("x-{3}y")
        #expect(product.path(from: factor).first?.meaning == nil)
        let (tree, selection) = try TreeNotation.selection("2x-{3y}")
        #expect(
            tree.path(from: selection).first?.meaning
                == .operation(.mul, [.whole(WholeNumber(digits: "3", isNegative: true)!), .name(Name("y")!)]))
        #expect(try TreeNotation.selection("2x-{3y}+").tree.path(from: selection).allSatisfy { $0.meaning == nil })
    }
}

extension Structure {
    /// Whether `part` is this structure or one of its parts, at any depth.
    func holds(_ part: Structure) -> Bool {
        var pending = [self]
        while let next = pending.popLast() {
            if next == part { return true }
            switch next {
            case .operation(_, let children), .function(_, let children): pending += children
            case .matrix(let rows): pending += rows.flatMap { $0 }
            case .whole, .decimal, .name, .constant: break
            }
        }
        return false
    }
}
