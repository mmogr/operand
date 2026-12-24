import SwiftUI
import Testing

@testable import Keypad

/// The keypad drawn at the width an iPhone Duo opened upright gives it, in a
/// window that is not shown, and pressed as VoiceOver presses.
@MainActor
struct WideKeypadTests {
    @Test func theTabsKeysAreDrawnLeftOfTheDigitsAndBothTypeInOneLine() async throws {
        let keypad = try await Drawn(KeypadFace(), width: 669, height: 320)
        #expect(keypad.keys.count == 35 && keypad.keys.allSatisfy { $0.frame.width >= 44 && $0.frame.height >= 44 })
        let changing = keypad.keys.filter { $0.key.place.part == .tab(.basic) }
        let fixed = keypad.keys.filter { $0.key.place.part != .tab(.basic) }
        #expect(changing.count == 12)
        let end = try #require(changing.map(\.frame.maxX).max())
        let start = try #require(fixed.map(\.frame.minX).min())
        #expect(start - end > KeypadView.spacing, "a gap wider than between two keys")

        let pressed = try ["7", "fraction", "2"].map { name in
            try #require(keypad.keys.first { $0.key.name == name })
        }
        for key in pressed { #expect(key.element.accessibilityPerformPress?() == true) }
        #expect(keypad.sent.actions == pressed.map(\.key.action))
    }

    /// The row over `=` is moved in from the keypad's edge, over the four keys
    /// at the end of the row above.
    @Test func whatEqualsOffersIsOverTheLastFourKeysOfTheRowAbove() async throws {
        let width = 669.0
        let keypad = try await Drawn(KeypadFace(), width: width, height: 276)
        func frame(_ name: String) throws -> CGRect { try #require(keypad.keys.first { $0.key.name == name }).frame }
        let equals = try #require(keypad.keys.first { $0.key.name == "equals" })
        let row = HeldRow(
            KeyTable.held(on: equals.key).count, over: equals.frame,
            within: CGRect(x: 0, y: 0, width: width, height: 276))
        #expect(equals.key.place.wide.row > 0)
        let (first, last) = (try frame("6"), try frame("next slot"))
        #expect(abs(row.frame.minX - first.minX) <= 1 && abs(row.frame.maxX - last.maxX) <= 1)
    }
}

/// A keypad in a window that is not shown, with where each key is, up from the
/// foot of the keypad, and what presses of them send.
@MainActor
private struct Drawn {
    final class Sent {
        var actions: [KeyAction] = []
    }
    /// A key as it is drawn.
    struct Place {
        let key: Key
        let frame: CGRect
        let element: AnyObject
    }
    let sent = Sent()
    let keys: [Place]
    private let window: NSWindow

    init(_ face: KeypadFace, width: Double, height: Double) async throws {
        let sent = sent
        let host = NSHostingView(rootView: KeypadView(face: face) { sent.actions.append($0) })
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        let shown = KeypadViewTests.keys(face, KeypadArrangement(width: width))
        var elements: [String: AnyObject] = [:]
        for _ in 0..<100 where elements.count < shown.count {
            // SwiftUI makes the elements only once something reads the screen,
            // as this says to it, each time as another test may say it no
            // longer does. The Swift name of the method is deprecated.
            NSApplication.shared.perform(
                NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface"
            )
            for element in Self.elements(under: host) {
                if let name = element.accessibilityLabel?() { elements[name] = element }
            }
            if elements.count < shown.count { try await Task.sleep(for: .milliseconds(20)) }
        }
        let corner = window.frame.origin
        keys = try shown.map { key in
            let element = try #require(elements[key.name], "\(key.name)")
            let frame = try #require(element.accessibilityFrame?(), "\(key.name)")
            return Place(key: key, frame: frame.offsetBy(dx: -corner.x, dy: -corner.y), element: element)
        }
    }

    /// Every element beneath `view` that a reader of the screen is told of.
    private static func elements(under view: AnyObject) -> [AnyObject] {
        let children = (view.accessibilityChildren?() ?? []).map { $0 as AnyObject }
        return children + children.flatMap { elements(under: $0) }
    }
}
