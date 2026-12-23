import ExpressionCore
import MathLayout

/// Makes the nodes of a test's trees with the public initialisers, each
/// with an identity counted from 1 in the order it is made.
final class Trees {
    private var made: Int

    /// Nodes whose identities count from `first`.
    init(first: Int = 1) {
        made = first - 1
    }

    /// A node of `kind`.
    func node(_ kind: NodeKind) -> Node {
        made += 1
        return Node(id: NodeID(made), kind: kind)
    }

    /// One node for each character: a digit, `.`, `+`, `-`, `*`, `/`, `=`, `<`,
    /// `!`, `,`, `π` or `∞`, and any other letter as a one-letter name.
    func row(_ text: String) -> Slot {
        Slot(text.map { node(Self.kind($0)) })
    }

    /// One case per character the notation has; the lint counts each as a
    /// branch.
    static func kind(_ character: Character) -> NodeKind {  // swiftlint:disable:this cyclomatic_complexity
        switch character {
        case "0"..."9": .digit(Digit(Int(String(character))!)!)
        case ".": .decimalPoint
        case "+": .plus
        case "-": .minus
        case "*": .times
        case "/": .divide
        case "=": .equals
        case "<": .comparison(.less)
        case "!": .factorial
        case "°": .degree
        case ",": .comma
        case "π": .constant(.pi)
        case "∞": .constant(.infinity)
        default: .name(Name(String(character))!)
        }
    }

    /// The tree whose line holds `nodes`.
    static func tree(_ nodes: [Node]) throws -> ExpressionTree {
        try ExpressionTree(root: Slot(nodes))
    }
}

extension Layout {
    /// The box for `content`.
    func box(_ content: BoxContent) -> LayoutBox? {
        boxes.first { $0.content == content }
    }

    /// The boxes whose parent is the box at `index`, in reading order.
    func children(of index: Int) -> [LayoutBox] {
        boxes.filter { $0.parent == index }
    }

    /// The pieces of the box for `content`.
    func pieces(of content: BoxContent) -> [Piece] {
        guard let index = boxes.firstIndex(where: { $0.content == content }) else { return [] }
        return pieces.filter { $0.box == index }
    }
}

/// Whether two lengths agree to within a billionth of an em.
func near(_ left: Double, _ right: Double) -> Bool {
    abs(left - right) < 1e-9
}

func near(_ left: Rect?, _ right: Rect) -> Bool {
    guard let left else { return false }
    return near(left.left, right.left) && near(left.top, right.top) && near(left.width, right.width)
        && near(left.height, right.height)
}

extension BoxContent {
    /// The box of the slot of `role` in `template`.
    static func slot(_ role: SlotRole, of template: Node) -> BoxContent {
        .slot(.slot(role, template: template.id))
    }
}
