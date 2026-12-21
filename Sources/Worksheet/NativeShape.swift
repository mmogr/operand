import EngineInterface
import ExpressionCore

extension Structure {
    /// Whether the structure is made only of what the native arithmetic
    /// works on: whole numbers, decimals, sums, products, quotients and
    /// powers. It is found without working anything out, so a power whose
    /// exponent is not whole, which the native arithmetic leaves to the
    /// engine, is of this shape too. It is walked with a list of its own.
    var isNativeShaped: Bool {
        var pending = [self]
        while let structure = pending.popLast() {
            switch structure {
            case .whole, .decimal: continue
            case .operation(let head, let children) where [.add, .mul, .div, .pow].contains(head):
                pending += children
            default: return false
            }
        }
        return true
    }
}

extension EngineRequest {
    /// Whether the native arithmetic works the request out: a line typed,
    /// asking for its structure simplified, of the native arithmetic's
    /// shape.
    var isNative: Bool {
        operation == .simplify && arguments.isEmpty && expression.isNativeShaped
    }
}
