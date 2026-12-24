import SwiftUI
import Testing

@testable import Keypad

/// What VoiceOver has of the keypad's keys, read from the view as it is drawn.
@MainActor struct HoldingKeyTests {
    /// Has SwiftUI make what is read aloud, as it does for VoiceOver alone.
    private static func readAloud(_ isOn: Bool) {
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: isOn, with: "AXEnhancedUserInterface")
    }

    @Test func equalsHasAnActionForEachInequalityByItsNameAndAPressTypesEquals() async throws {
        final class Sent {
            var actions: [KeyAction] = []
        }
        let sent = Sent()
        let view = KeypadView(face: KeypadFace(), send: { sent.actions.append($0) })
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 390, height: 400)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        Self.readAloud(true)
        defer { Self.readAloud(false) }
        var elements: [AnyObject] = []
        for _ in 0..<100 where elements.isEmpty {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
            elements = (host.accessibilityChildren() ?? []).map { $0 as AnyObject }
        }
        let equals = try #require(elements.first { $0.accessibilityLabel?() == "equals" })
        #expect(equals.accessibilityRole?() == .button)
        #expect(equals.accessibilityPerformPress?() == true)
        #expect(sent.actions == [.edit(.insert(.equals))])
        var typed: [String: [KeyAction]] = [:]
        for action in try #require(equals.accessibilityCustomActions?()) {
            sent.actions = []
            #expect(action.handler?() == true)
            typed[action.name] = sent.actions
        }
        #expect(
            typed == [
                "is less than": [.edit(.insert(.comparison(.less)))],
                "is greater than": [.edit(.insert(.comparison(.greater)))],
                "is less than or equal to": [.edit(.insert(.comparison(.lessOrEqual)))],
                "is greater than or equal to": [.edit(.insert(.comparison(.greaterOrEqual)))],
            ])
    }
}
