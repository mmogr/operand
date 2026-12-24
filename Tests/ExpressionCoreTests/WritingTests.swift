import TestSupport
import Testing

@testable import ExpressionCore

/// Writing a structure as a tree: what each form is written as, and each
/// refusal. A fraction whose top has a sign is in `FractionSignTests`.
struct WritingTests {
    static let forms: [(structure: String, row: String)] = [
        (#"["add","x",-1]"#, "x-1"), (#"["mul",-1,"x"]"#, "-x"), (#"["mul",-5,"x"]"#, "-5x"),
        (#"["mul",-1,5]"#, "-1*5"), (#"["add","x",["mul",-1,1]]"#, "x-1*1"),
        (#"["add","x",["mul",-1,"y","z"]]"#, "x-yz"),
        (#"["mul",2,["add","x",1]]"#, "2@br(x+1)"), (#"["mul","x",["add","y",1]]"#, "x*@br(y+1)"),
        (#"["mul","x",2]"#, "x*2"),
        (#"["mul","x",-2]"#, "x*-2"), (#"["mul",-1,["mul",2,"x"]]"#, "-@br(2x)"),
        (#"["add","a",["add","b","c"]]"#, "a+@br(b+c)"),
        (#"["div",1,2]"#, "@frac(1;2)"), (#"["pow",-2,2]"#, "@pow(-2;2)"),
        (#"["decimal",5,1]"#, "0.5"), (#"["decimal",5,0]"#, "5."), (#"["decimal",-150,2]"#, "-1.50"),
        (#"["factorial",-5]"#, "@br(-5)!"), (#"["factorial",["factorial",5]]"#, "@br(5!)!"),
        (#"["mul","x",["factorial",["add","y",1]]]"#, "x*@br(y+1)!"),
        (#"["root","x",3]"#, "@root(3;x)"), (#"["sqrt",2]"#, "@sqrt(2)"), (#"["abs",["mul",-1,"x"]]"#, "@abs(-x)"),
        (#"["lt","y",["add","x",1]]"#, "y<x+1"), (#"["gt","x",1]"#, "x>1"), (#"["le","x",1]"#, "x≤1"),
        (#"["ge",["pow","x",2],-1]"#, "@pow(x;2)≥-1"),
        (#"["eq","x",1]"#, "x=1"), (#"["define",["f","x"],["pow","x",2]]"#, "@f(x):=@pow(x;2)"),
        (#"["define","a",2]"#, "a:=2"),
        (#"["besselj",0,"x"]"#, "@besselj(0,x)"), (#"["integral","x","x",0,1]"#, "@int(0;1;x;x)"),
        (#"["sum","k","k",1,"n"]"#, "@sum(k;1;n;k)"), (#"["limit","x","x",0]"#, "@lim(x;0;x)"),
        (#"["derivative","y","x"]"#, "@diff(x;y)"), (#"["mul",2,["constant","pi"]]"#, "2π"),
        (#"["tuple",1,2]"#, "@br(1,2)"), (#"["tuple",["eq","x",1],-2]"#, "@br(x=1,-2)"),
        (#"["mul","x",["tuple",1,2]]"#, "x*@br(1,2)"), (#"["factorial",["tuple",1,2]]"#, "@br(1,2)!"),
        (#"["mul",3,["pow",2,"n"]]"#, "3*@pow(2;n)"), (#"["mul",["decimal",602,2],["pow",10,23]]"#, "6.02*@pow(10;23)"),
        (#"["mul",2,["pow",-3,2]]"#, "2*@pow(-3;2)"), (#"["mul","x",["pow","x",2]]"#, "x@pow(x;2)"),
        (#"["mul",2,["div",1,2]]"#, "2*@frac(1;2)"), (#"["mul",2,["div","x",3]]"#, "2@frac(x;3)"),
        (#"["mul",2,["div",-1,2]]"#, "2@frac(-1;2)"),
        (#"["factorial",["matrix",["x"]]]"#, "@mat1x1(x)!"), (#"["mul","x",["matrix",["y"]]]"#, "x*@mat1x1(y)"),
        (#"["mul",2,["matrix",["x"]]]"#, "2*@mat1x1(x)"),
        (#"["mul",2,["pow",["matrix",[1]],2]]"#, "2*@pow(@mat1x1(1);2)"),
        (#"["mul",["matrix",[1]],["matrix",[2]]]"#, "@mat1x1(1)*@mat1x1(2)"),
        (#"["pow",["matrix",[1,2]],2]"#, "@pow(@mat1x2(1;2);2)"),
        (#"["mul",2,["pow",["div",1,2],2]]"#, "2*@pow(@frac(1;2);2)"),
        (#"["mul",2,["pow",["pow",["mul",["div",1,2],"x"],2],3]]"#, "2*@pow(@pow(@frac(1;2)x;2);3)"),
        (#"["mul","x",["pow",["div",1,2],2]]"#, "x*@pow(@frac(1;2);2)"),
        (#"["mul",2,["factorial",["div",1,2]]]"#, "2*@frac(1;2)!"),
        (#"["mul","x",["pow",["pow",2,3],4]]"#, "x*@pow(@pow(2;3);4)"),
        (#"["mul","x",["pow",["mul",["pow",2,3],"y"],2]]"#, "x*@pow(@pow(2;3)y;2)"),
        (#"["mul","x",["pow",["add",["add",2,"x"],1],2]]"#, "x*@pow(@br(2+x)+1;2)"),
        (#"["mul","x",["pow",2,3]]"#, "x*@pow(2;3)"), (#"["pow",-2,2]"#, "@pow(-2;2)"),
        (#"["mul",["pow","x",2],["pow",3,2]]"#, "@pow(x;2)*@pow(3;2)"),
        (#"["mul",2,["pow",["decimal",5,1],2]]"#, "2*@pow(0.5;2)"),
        (#"["add","x",["mul",-1,["factorial",3]]]"#, "x-3!"),
        (#"["pow",["mul",-1,"x"],2]"#, "@pow(-x;2)"), (#"["mul",-1,["pow","x",2]]"#, "-@pow(x;2)"),
        (#"["factorial",["pow","x",2]]"#, "@pow(x;2)!"), (#"["pow","x",["factorial",2]]"#, "@pow(x;2!)"),
        (#"["mul","x",["pow",["mul",-1,"y"],2]]"#, "x*@pow(-y;2)"),
        (#"["mul",-1,["factorial",3]]"#, "-3!"), (#"["mul",["factorial",3],["factorial",2]]"#, "3!*2!"),
        (#"["mul",-1,-3]"#, "-1*-3"), (#"["add","x",["mul",-1,-3]]"#, "x-1*-3"),
    ]

    @Test func eachFormIsWrittenAsTheRowThatReadsBackAsIt() throws {
        for (text, row) in Self.forms {
            let structure = try Structure(encoded: StructureCodingTests.wrapped(text))
            let tree = try ExpressionTree(writing: structure, ids: IdentitySource())
            #expect(TreeNotation.text(tree) == row, "\(text)")
            #expect(try tree.read() == structure, "\(text)")
        }
    }

    private func refusal(_ structure: Structure, ids: IdentitySource = IdentitySource()) -> WritingRefusal? {
        do {
            _ = try ExpressionTree(writing: structure, ids: ids)
            return nil
        } catch {
            return error
        }
    }

    private func structure(_ text: String) throws -> Structure {
        try Structure(encoded: StructureCodingTests.wrapped(text))
    }

    @Test func whatATreeCannotHoldIsRefusedByName() throws {
        let wide = Structure.matrix([Array(repeating: .whole(WholeNumber(digits: "1")!), count: 11)])
        #expect(refusal(wide) == .tooLarge)
        #expect(refusal(.matrix([])) == .malformed)
        #expect(refusal(try structure(#"["abs",["matrix",[1,2],[3,4]]]"#)) == .barsAroundAMatrix)
        #expect(refusal(.matrix([[.name(Name("x")!)], []])) == .malformed)
        #expect(refusal(try structure(#"["list",1,2]"#)) == .listNotHeld)
        #expect(refusal(try structure(#"["tuple",["define","a",1],2]"#)) == .relationInsideASlot)
        #expect(refusal(try structure(#"["div",["eq","x",1],2]"#)) == .relationInsideASlot)
        #expect(refusal(try structure(#"["add",1,["define","a",2]]"#)) == .relationInsideASlot)
        for head in ["lt", "gt", "le", "ge"] {
            #expect(refusal(try structure(#"["tuple",["\#(head)","a",1],2]"#)) == .relationInsideASlot)
            #expect(refusal(try structure(#"["mul",2,["\#(head)","a",1]]"#)) == .relationInsideASlot)
        }
        #expect(refusal(try structure(#"["integral","x",2]"#)) == .variableNotAName)
        #expect(refusal(.function(Name("add")!, [.name(Name("x")!)])) == .functionNameIsAHead)
        #expect(refusal(try structure(#"["define",2,1]"#)) == .definitionLeftSide)
        #expect(refusal(try structure(#"["define",["f",1],1]"#)) == .definitionLeftSide)
        #expect(
            refusal(try structure(#"["add",1,2]"#), ids: IdentitySource(first: NodeID.maximum)) == .identitiesExhausted)
    }

    @Test func aStructureBuiltWrongInCodeIsRefusedByName() {
        let name = Structure.name(Name("x")!)
        #expect(refusal(.operation(.add, [])) == .malformed)
        #expect(refusal(.operation(.pow, [name])) == .malformed)
        #expect(refusal(.function(Name("f")!, [])) == .malformed)
        #expect(refusal(.decimal(WholeNumber(digits: "1")!, scale: -1)) == .malformed)
        #expect(refusal(.operation(.add, [name, .operation(.div, [name])])) == .malformed)
    }

    @Test func writingAtEachDepthBoundFitsASmallStack() {
        let nested = { (depth: Int) in
            (0..<depth).reduce(Structure.name(Name("x")!)) { inner, _ in
                .operation(.pow, [inner, .whole(WholeNumber(digits: "2")!)])
            }
        }
        let fits = nested(ExpressionTree.maximumDepth)
        let deepest = nested(Structure.maximumDepth - 1)
        #expect(throws: Never.self) { try deepest.checkBounds() }
        #expect(SmallStack.run { (try? ExpressionTree(writing: fits, ids: IdentitySource()).read()) == fits })
        #expect(
            SmallStack.run {
                do {
                    _ = try ExpressionTree(writing: deepest, ids: IdentitySource())
                    return false
                } catch let refusal as WritingRefusal {
                    return refusal == .tooLarge
                } catch {
                    return false
                }
            })
    }

    @Test func aStructureTooLargeForATreeIsRefusedAndNeverCutShort() throws {
        let digits = String(repeating: "7", count: ExpressionTree.maximumNodes + 1)
        #expect(refusal(.whole(WholeNumber(digits: digits)!)) == .tooLarge)
        let fits = String(repeating: "7", count: ExpressionTree.maximumNodes)
        #expect(refusal(.whole(WholeNumber(digits: fits)!)) == nil)
        let nested = { (depth: Int) in
            (0..<depth).reduce(Structure.name(Name("x")!)) { inner, _ in .operation(.abs, [inner]) }
        }
        #expect(refusal(nested(ExpressionTree.maximumDepth)) == nil)
        #expect(refusal(nested(ExpressionTree.maximumDepth + 1)) == .tooLarge)
        #expect(refusal(nested(Structure.maximumDepth + 1)) == .tooLarge)
    }
}
