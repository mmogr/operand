import ExpressionCore
import SwiftUI
import Testing

@testable import Keypad

/// What VoiceOver has of the keypad's keys, read from the view as it is drawn. One
/// at a time, as each says when it is done that nothing reads the screen.
@MainActor @Suite(.serialized) struct HoldingKeyTests {
    /// Has SwiftUI make what is read aloud, as it does for VoiceOver alone.
    private static func readAloud(_ isOn: Bool) {
        NSApplication.shared.perform(
            NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: isOn, with: "AXEnhancedUserInterface")
    }

    @Test func equalsHasAnActionForEachInequalityByItsNameAndAPressTypesEquals() async throws {
        let equals = KeyAction.edit(.insert(.equals))
        #expect(
            try await Self.sent(by: "equals", on: .basic) == [
                nil: equals,
                "is less than": .edit(.insert(.comparison(.less))),
                "is greater than": .edit(.insert(.comparison(.greater))),
                "is less than or equal to": .edit(.insert(.comparison(.lessOrEqual))),
                "is greater than or equal to": .edit(.insert(.comparison(.greaterOrEqual))),
            ])
    }

    @Test func fHasAnActionForGAndHByItsNameAndAPressTypesF() async throws {
        func call(_ name: String) throws -> KeyAction {
            .edit(.insertCall(try #require(Name(name)), argument: try #require(Name("x"))))
        }
        #expect(
            try await Self.sent(by: "f of x", on: .calculus) == [
                nil: try call("f"), "g of x": try call("g"), "h of x": try call("h"),
            ])
    }

    @Test func aPowerOfEHasAnActionForEByItsNameAndAPressTypesThePower() async throws {
        #expect(
            try await Self.sent(by: "e to a power", on: .basic) == [
                nil: .edit(.insertPowerOfE), "the constant e": .edit(.insert(.constant(.euler))),
            ])
    }

    /// What a press of the key named `name` sends, and by its name what each of
    /// its actions does.
    private static func sent(by name: String, on tab: KeypadTab) async throws -> [String?: KeyAction] {
        final class Sent {
            var actions: [KeyAction] = []
        }
        let sent = Sent()
        let view = KeypadView(face: KeypadFace(tab: tab), send: { sent.actions.append($0) })
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 390, height: 400)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { readAloud(false) }
        var found: AnyObject?
        for _ in 0..<100 where found == nil {
            // Said again each time, as another test may say that nothing reads.
            readAloud(true)
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
            found = (host.accessibilityChildren() ?? []).map { $0 as AnyObject }
                .first { $0.accessibilityLabel?() == name }
        }
        let key = try #require(found)
        #expect(key.accessibilityRole?() == .button)
        #expect(key.accessibilityPerformPress?() == true)
        var typed: [String?: KeyAction] = [nil: try #require(sent.actions.first)]
        for action in try #require(key.accessibilityCustomActions?()) {
            sent.actions = []
            #expect(action.handler?() == true)
            #expect(sent.actions.count == 1)
            typed[action.name] = sent.actions.first
        }
        return typed
    }
}
