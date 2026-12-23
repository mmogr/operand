import ExpressionCore
import SwiftUI
import Testing

@testable import Editor

@MainActor
struct TapGesturesTests {
    @Test func aTapIsTheSecondOfTwoOnlySoonAfterAFirstInItsPlace() {
        let start = ContinuousClock.now
        let (first, second) = (
            LastTap(time: start, isSecond: false, lifted: nil), LastTap(time: start, isSecond: true, lifted: nil)
        )
        let (soon, late) = (start + .milliseconds(200), start + .milliseconds(390))
        #expect(first.isFollowed(at: soon, count: 2))
        #expect(!first.isFollowed(at: soon, count: 1), "a tap in another place")
        #expect(!first.isFollowed(at: late, count: 2), "one the system still counts in the run")
        #expect(first.isFollowed(at: soon, count: 3), "the second after such a one")
        #expect(!second.isFollowed(at: soon, count: 3), "the third of three")
    }

    /// The action is the element's own, so it rests on no touch.
    @Test func activatingAnExpressionTapsItsMiddle() async throws {
        let digits = (1...4).map { Node(id: NodeID($0), kind: .digit(Digit($0)!)) }
        let tree = try ExpressionTree(root: Slot(digits))
        final class Told {
            var taps: [Cursor] = []
        }
        let told = Told()
        let tapped = ExpressionView(tree, onDoubleTap: { _ in }, onTap: { told.taps.append($0) })
        #expect(try await Self.activate(tapped))
        #expect(told.taps == [Cursor(slot: .root, offset: 2)])
        #expect(try await !Self.activate(ExpressionView(tree)))
    }

    /// Activates `view` as VoiceOver does, in a window that is not shown, and
    /// gives whether it has an action for that.
    private static func activate(_ view: ExpressionView) async throws -> Bool {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        // SwiftUI makes the elements only once something reads the screen, as
        // this says to it. The Swift name of the method is deprecated.
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
        for _ in 0..<100 {
            let elements = (host.accessibilityChildren() ?? []).map { $0 as AnyObject }
            if let element = elements.first(where: { $0.accessibilityLabel?() == "Expression" }) {
                return element.accessibilityPerformPress?() ?? false
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw NotFound()
    }

    private struct NotFound: Error {}
}
