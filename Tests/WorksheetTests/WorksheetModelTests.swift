import EngineInterface
import ExpressionCore
import Testing

@testable import Worksheet

/// A worksheet is sections of lines, and every change is a function from
/// one worksheet value to the next, after which each line's state is worked
/// out again from its expression.
struct WorksheetModelTests {
    @Test func aNewWorksheetIsOneUntitledSectionWithNoLines() {
        let worksheet = Worksheet()
        #expect(worksheet.sections.count == 1)
        #expect(worksheet.sections[0].title.isEmpty && worksheet.sections[0].lines.isEmpty)
        #expect(worksheet == Worksheet())
    }

    @Test func aLineHoldsItsExpressionAndTheNumberTheNativeArithmeticWorksItOutTo() async throws {
        let worksheet = try await Worksheet().typing(#"["add",["div",1,2],["div",1,3]]"#, "7")
        let lines = worksheet.lines
        #expect(lines[0].expression == (try Typed.tree(#"["add",["div",1,2],["div",1,3]]"#)))
        #expect(lines[0].origin == nil)
        #expect(
            lines[0].state
                == .answered(
                    .number(try Typed.number(#"["div",5,6]"#)),
                    for: try Self.simplify(#"["add",["div",1,2],["div",1,3]]"#)))
        #expect(lines[1].state == .answered(.number(try Typed.number("7")), for: try Self.simplify("7")))
        #expect(lines.allSatisfy { $0.state.sentence == nil })
    }

    @Test func aLineAnOperationMadeHoldsTheOperationAndTheLineItCameFromAndAsksTheEngine() async throws {
        let typed = try await Worksheet().typing(#"["eq",["add",["mul",2,"x"],3],7]"#)
        let source = typed.lines[0]
        let origin = Origin(operation: .solve, arguments: [try Typed.structure(#""x""#)], source: source.id)
        let worksheet = try await typed.changing(
            .insertLine(source.expression, origin: origin, section: typed.sections[0].id, index: 1))
        let made = worksheet.lines[1]
        #expect(made.origin == origin)
        #expect(made.id != source.id)
        #expect(
            made.state
                == .waiting(
                    EngineRequest(
                        operation: .solve, expression: try source.expression.read(),
                        arguments: [try Typed.structure(#""x""#)])))
    }

    @Test func anOperationLineIsNotWorkedOutNativelyAndATypedLineIsOnlyWhenItCanBe() async throws {
        let typed = try await Worksheet().typing(#"["div",1,3]"#, #"["add","x",1]"#)
        let origin = Origin(
            operation: .approximate, arguments: [try Typed.structure("10")], source: typed.lines[0].id)
        let worksheet = try await typed.changing(
            .insertLine(typed.lines[0].expression, origin: origin, section: typed.sections[0].id, index: 2))
        #expect(worksheet.lines[1].state == .waiting(try Self.simplify(#"["add","x",1]"#)))
        #expect(
            worksheet.lines[2].state
                == .waiting(
                    EngineRequest(
                        operation: .approximate, expression: try Typed.structure(#"["div",1,3]"#),
                        arguments: [try Typed.structure("10")])))
    }

    @Test func anEquationAListATupleAMatrixOrALoneNameOrConstantAsksNothingAndIsShownAsTyped() async throws {
        let worksheet = try await Worksheet().typing(
            #"["eq",["add",["mul",2,"y"],3],7]"#, #"["tuple",1,2]"#, #""y""#, #"["constant","pi"]"#,
            #"["matrix",[1,2],[3,4]]"#,
            #"["mul",2,"y"]"#)
        #expect(worksheet.lines.prefix(5).allSatisfy { $0.state == .asTyped && $0.state.sentence == nil })
        #expect(worksheet.lines[5].state == .waiting(try Self.simplify(#"["mul",2,"y"]"#)))
        let source = worksheet.lines[0]
        let origin = Origin(operation: .solve, arguments: [try Typed.structure(#""y""#)], source: source.id)
        let solved = try await worksheet.changing(
            .insertLine(source.expression, origin: origin, section: worksheet.sections[0].id, index: 5))
        #expect(
            solved.lines[5].state
                == .waiting(
                    EngineRequest(
                        operation: .solve, expression: try source.expression.read(),
                        arguments: [try Typed.structure(#""y""#)])))
    }

    @Test func anAngleInDegreesGoesToTheEngineAsItWasRead() async throws {
        let worksheet = try await Worksheet().typing(#"["sin",["degrees",30]]"#)
        #expect(worksheet.lines[0].state == .waiting(try Self.simplify(#"["sin",["degrees",30]]"#)))
    }

    @Test func anEditWorksTheLineOutAgainAndShowsNoEarlierResult() async throws {
        let typed = try await Worksheet().typing(#"["add",1,1]"#)
        let id = typed.lines[0].id
        let edited = try await typed.changing(.editLine(id, try Typed.tree(#"["add","x",1]"#)))
        #expect(edited.line(id)?.state == .waiting(try Self.simplify(#"["add","x",1]"#)))
        let emptied = try await edited.changing(.editLine(id, .empty))
        #expect(emptied.line(id)?.state == .empty)
        let unfinished = try await emptied.changing(.editLine(id, try Typed.unfinished()))
        guard case .refused(.unreadable(let refusal)) = unfinished.line(id)?.state else {
            Issue.record("a line part way through being typed is not refused")
            return
        }
        #expect(refusal.reason == .missingOperand)
    }

    @Test func eachRefusalOfTheNativeArithmeticIsSaidInASentence() async throws {
        let worksheet = try await Worksheet().typing(#"["div",1,0]"#, #"["pow",10,100000]"#, "1")
        #expect(worksheet.lines[0].state.sentence == "This divides by zero.")
        #expect(worksheet.lines[1].state.sentence == "This is too large to work out.")
        let unfinished = try await worksheet.changing(.editLine(worksheet.lines[2].id, try Typed.unfinished()))
        #expect(unfinished.lines[2].state.sentence == "This operator has nothing on one side of it.")
        #expect(unfinished.lines[2].state.unreadablePart == Selection(slot: .root, range: 1..<2))
        #expect(unfinished.lines[0].state.unreadablePart == nil)
    }

    @Test func everySentenceALineSaysIsOneLineThatStartsWithACapitalAndEndsWithAFullStop() async throws {
        let worksheet = try await Worksheet().typing(#"["div",1,0]"#, #"["pow",10,100000]"#, "1")
        let unfinished = try await worksheet.changing(.editLine(worksheet.lines[2].id, try Typed.unfinished()))
        let sentences = unfinished.lines.compactMap(\.state.sentence)
        #expect(sentences.count == 3)
        for text in sentences {
            #expect(text.count <= Sentence.maximumLength && !text.contains("\n"), "\(text)")
            #expect(text.first?.isUppercase == true && text.last == ".", "\(text)")
        }
    }

    @Test func linesAreGivenIdentitiesByCountingAndNoneIsGivenTwice() async throws {
        let typed = try await Worksheet().typing("1", "2", "3")
        let removed = try await typed.changing(.removeLine(typed.lines[2].id))
        let again = try await removed.typing("4")
        #expect(Set(again.lines.map(\.id) + typed.lines.map(\.id)).count == 4)
        #expect(try await Worksheet().typing("1", "2", "3") == typed)
    }

    @Test func aLineMovesWithinItsSectionAndToAnother() async throws {
        let typed = try await Worksheet().typing("1", "2", "3")
        let ids = typed.lines.map(\.id)
        let section = typed.sections[0].id
        let moved = try await typed.changing(.moveLine(ids[0], section: section, index: 2))
        #expect(moved.lines.map(\.id) == [ids[1], ids[2], ids[0]])
        let twoSections = try await typed.changing(.insertSection(title: "Second", index: 1))
        let other = twoSections.sections[1].id
        let across = try await twoSections.changing(.moveLine(ids[1], section: other, index: 0))
        #expect(across.sections.map { $0.lines.map(\.id) } == [[ids[0], ids[2]], [ids[1]]])
        #expect(throws: ChangeRefusal.noSuchPlace(3)) {
            try typed.applying(.moveLine(ids[0], section: section, index: 3))
        }
    }

    @Test func aRemovedSectionsLinesJoinTheSectionBeforeOrTheOneAfterIfItWasFirst() async throws {
        let worksheet = try await Worksheet().typing("1").changing(.insertSection(title: "B", index: 1)).typing("2")
            .changing(.insertSection(title: "C", index: 2)).typing("3")
        let ids = worksheet.lines.map(\.id)
        let middle = try await worksheet.changing(.removeSection(worksheet.sections[1].id))
        #expect(middle.sections.map(\.title) == ["", "C"])
        #expect(middle.sections.map { $0.lines.map(\.id) } == [[ids[0], ids[1]], [ids[2]]])
        let first = try await worksheet.changing(.removeSection(worksheet.sections[0].id))
        #expect(first.sections.map(\.title) == ["B", "C"])
        #expect(first.sections.map { $0.lines.map(\.id) } == [[ids[0], ids[1]], [ids[2]]])
        let one = try await Worksheet().typing("1")
        #expect(throws: ChangeRefusal.onlySection) { try one.applying(.removeSection(one.sections[0].id)) }
    }

    @Test func aSectionIsRetitledWithOneLineOfTextAtMostAHundredScalarsLong() async throws {
        let worksheet = Worksheet()
        let id = worksheet.sections[0].id
        #expect(
            try worksheet.applying(.retitleSection(id, title: "Forces, in newtons")).sections[0].title
                == "Forces, in newtons")
        #expect(
            try worksheet.applying(.retitleSection(id, title: String(repeating: "é", count: 100))).sections[0].title
                .count == 100)
        // The zero-width joiner and non-joiner are the format characters a
        // title may hold: a family emoji and Persian need them.
        for title in [
            "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}",
            "\u{0645}\u{06CC}\u{200C}\u{062E}\u{0648}\u{0627}\u{0647}\u{0645}",
        ] {
            #expect(try worksheet.applying(.retitleSection(id, title: title)).sections[0].title == title)
        }
        // A hundred characters of an e and an acute accent are two hundred scalars.
        let accented = String(repeating: "e\u{301}", count: 100)
        for title in [
            String(repeating: "a", count: 101), accented, "Two\nlines", "Tab\there", "Mark\u{200E}", "\u{2028}",
        ] {
            #expect(throws: ChangeRefusal.notATitle) { try worksheet.applying(.retitleSection(id, title: title)) }
            #expect(throws: ChangeRefusal.notATitle) { try worksheet.applying(.insertSection(title: title, index: 1)) }
        }
    }

    @Test func aChangeToWhatIsNotThereIsRefused() async throws {
        let worksheet = try await Worksheet().typing("1")
        let section = worksheet.sections[0].id
        let missing = LineID(99)
        let tree = try Typed.tree("2")
        #expect(throws: ChangeRefusal.noSuchLine(missing)) { try worksheet.applying(.editLine(missing, tree)) }
        #expect(throws: ChangeRefusal.noSuchLine(missing)) { try worksheet.applying(.removeLine(missing)) }
        #expect(throws: ChangeRefusal.noSuchLine(missing)) {
            try worksheet.applying(.moveLine(missing, section: section, index: 0))
        }
        #expect(throws: ChangeRefusal.noSuchLine(missing)) {
            try worksheet.applying(
                .insertLine(
                    tree, origin: Origin(operation: .expand, arguments: [], source: missing), section: section, index: 0
                ))
        }
        #expect(throws: ChangeRefusal.noSuchSection(SectionID(99))) {
            try worksheet.applying(.insertLine(tree, origin: nil, section: SectionID(99), index: 0))
        }
        #expect(throws: ChangeRefusal.noSuchSection(SectionID(99))) {
            try worksheet.applying(.removeSection(SectionID(99)))
        }
        #expect(throws: ChangeRefusal.noSuchPlace(2)) {
            try worksheet.applying(.insertLine(tree, origin: nil, section: section, index: 2))
        }
        #expect(throws: ChangeRefusal.noSuchPlace(-1)) {
            try worksheet.applying(.insertLine(tree, origin: nil, section: section, index: -1))
        }
        #expect(throws: ChangeRefusal.noSuchPlace(2)) { try worksheet.applying(.insertSection(title: "", index: 2)) }
    }

    @Test func aWorksheetHoldsAtMostAThousandLinesAndAHundredSections() async throws {
        var worksheet = Worksheet()
        let section = worksheet.sections[0].id
        for _ in 0..<Worksheet.maximumLines {
            worksheet = try worksheet.applying(.insertLine(.empty, origin: nil, section: section, index: 0))
        }
        #expect(throws: ChangeRefusal.tooManyLines) {
            try worksheet.applying(.insertLine(.empty, origin: nil, section: section, index: 0))
        }
        for _ in 1..<Worksheet.maximumSections {
            worksheet = try worksheet.applying(.insertSection(title: "", index: 0))
        }
        #expect(throws: ChangeRefusal.tooManySections) { try worksheet.applying(.insertSection(title: "", index: 0)) }
    }

    @Test func noIdentityIsGivenPastTheHighest() async throws {
        var worksheet = Worksheet()
        worksheet.nextIdentity = Worksheet.maximumIdentity
        let last = try await worksheet.changing(.insertSection(title: "", index: 1))
        #expect(last.sections[1].id == SectionID(Worksheet.maximumIdentity))
        #expect(throws: ChangeRefusal.identitiesExhausted) { try last.applying(.insertSection(title: "", index: 1)) }
    }

    @Test func aChangeLeavesTheWorksheetItWasAppliedToAsItWas() async throws {
        let worksheet = try await Worksheet().typing("1", #"["add","x",1]"#)
        let copy = worksheet
        let changed = try await worksheet.changing(.editLine(worksheet.lines[0].id, try Typed.tree("2")))
        #expect(worksheet == copy && changed != worksheet)
        #expect(changed.lines[0].state == .answered(.number(try Typed.number("2")), for: try Self.simplify("2")))
        #expect(worksheet.lines[0].state == .answered(.number(try Typed.number("1")), for: try Self.simplify("1")))
    }

    /// What a line typed as `expression` asks.
    static func simplify(_ expression: String) throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try Typed.structure(expression), arguments: [])
    }
}
