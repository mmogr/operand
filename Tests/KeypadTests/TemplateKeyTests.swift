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
            case .edit(.insertTemplate), .edit(.insertTemplateOverOperand), .edit(.insertPowerOfE):
                let tree = try #require(key.template, "\(key.name)")
                #expect(tree.root.nodes.count == 1, "\(key.name)")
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

    @Test func eachPagesTemplatesAreDrawnByTheCaller() {
        final class Asked {
            var trees: Set<ExpressionTree> = []
        }
        for face in KeypadViewTests.faces {
            let asked = Asked()
            let drawing = KeyDrawing(
                letter: { text, _ in Text(text) },
                template: {
                    asked.trees.insert($0)
                    return AnyView(Color.clear)
                })
            let view = KeypadView(face: face, drawing: drawing) { _ in }
            #expect(ImageRenderer(content: view.frame(width: 390, height: 520)).cgImage != nil)
            let keys = KeypadViewTests.rows(face).flatMap { $0 }.compactMap(\.key)
            #expect(asked.trees == Set(keys.compactMap(\.template)), "\(face)")
        }
    }
}
