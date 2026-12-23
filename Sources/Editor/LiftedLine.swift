import SwiftUI

/// A line held and lifted, to be dropped where the app takes one. Only this
/// app is given it, and as data and not as text, so a drop on another app or
/// on a field that takes text does nothing.
public struct LiftedLine: Hashable, Sendable, Codable, Transferable {
    public let id: Int

    public init(_ id: Int) {
        self.id = id
    }

    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .init(exportedAs: "com.mattogrady.operand.line")).visibility(.ownProcess)
    }
}

/// Lets a touch and hold lift the view as `line`, when there is one. A change
/// between one and none makes the view anew, so it is not to come while a
/// finger is down on it.
struct Lifting: ViewModifier {
    let line: LiftedLine?

    func body(content: Content) -> some View {
        if let line { content.draggable(line) } else { content }
    }
}
