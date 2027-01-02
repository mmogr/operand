import ExpressionCore
import SwiftUI
import Testing

@testable import Keypad

/// A key that types a template shows it as the caller draws it, and no other
/// key does.
@MainActor
struct TemplateKeyTests {
    @Test func everyTemplatesKeyHasItsTemplateButAFunctionsAndTheBrackets() throws {
        for key in KeyTable.keys {
            switch key.action {
            case .edit(.insertTemplate(.function)), .edit(.insertTemplate(.brackets)):
                #expect(key.template == nil, "\(key.name)")
            case .edit(.insertTemplate), .edit(.insertTemplateOverOperand), .edit(.insertPowerOfE),
                .edit(.insertSystem):
                let tree = try #require(key.template, "\(key.name)")
                #expect(tree.root.nodes.count == 1, "\(key.name)")
            case .edit(.insertCall):
                #expect(try #require(key.template, "\(key.name)").root.nodes.count == 2, "\(key.name)")
            default: #expect(key.template == nil, "\(key.name)")
            }
        }
        let power = try #require(KeyTable.keys.first { $0.name == "power" }?.template)
        let typed = try ExpressionTree.empty.applying(
            KeyTable.operand, at: Cursor(slot: .root, offset: 0), ids: IdentitySource())
        #expect(
            power.slot(.slot(.base, template: power.root.nodes[0].id))?.nodes.map(\.kind)
                == typed.tree.root.nodes.map(\.kind))
    }

    @Test func eachTabsTemplatesAreDrawnByTheCaller() {
        final class Asked {
            var trees: Set<ExpressionTree> = []
        }
        for face in KeypadViewTests.faces {
            let asked = Asked()
            let drawing = KeyDrawing(
                letter: { text, _, _ in Text(text) }, nameWidth: { _ in 20 },
                template: {
                    asked.trees.insert($0)
                    return AnyView(Color.clear)
                })
            let view = KeypadView(face: face, drawing: drawing, send: { _ in })
            #expect(ImageRenderer(content: view.frame(width: 390, height: 520)).cgImage != nil)
            #expect(asked.trees == Set(KeypadViewTests.keys(face).compactMap(\.template)), "\(face)")
        }
    }
}
