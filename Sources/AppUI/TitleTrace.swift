import SwiftUI
import UIKit

/// Scratch: what happens to a title's field, and the main thread held where `HOLD_AT` says for `HOLD_MS`.
@MainActor public enum TitleTrace {
    static let start = Date()
    static let at = ProcessInfo.processInfo.environment["HOLD_AT"] ?? ""
    static let ms = Double(ProcessInfo.processInfo.environment["HOLD_MS"] ?? "") ?? 0
    static let log = ProcessInfo.processInfo.environment["TRACE"].flatMap { path -> UnsafeMutablePointer<FILE>? in fopen(path, "a") }
    static func say(_ words: String) {
        guard let log else { return }
        fputs(String(format: "%7.3f ", Date().timeIntervalSince(start)) + words + "\n", log)
        fflush(log)
    }
    static let engineAt = ProcessInfo.processInfo.environment["ENGINE_AT"] ?? ""
    static var passed: Set<String> = []
    /// Waits for the place the engine is to begin to load at.
    public static func engineTurn() async {
        let parts = engineAt.split(separator: "+").map(String.init)
        while let place = parts.first, !passed.contains(place) { try? await Task.sleep(for: .milliseconds(20)) }
        if parts.count > 1 { try? await Task.sleep(for: .seconds(Double(parts[1]) ?? 0)) }
        say("engine begins")
    }
    public static func engineCame() { say("engine loaded") }
    static func hold(_ place: String) {
        passed.insert(place)
        guard at.split(separator: ",").contains(Substring(place)), ms > 0 else { return }
        say("held at \(place)")
        Thread.sleep(forTimeInterval: ms / 1000)
    }
    public static func begin() {
        say("== at \(at) \(ms)")
        let centre = NotificationCenter.default
        for (name, words) in [
            (UITextField.textDidBeginEditingNotification, "begin"), (UITextField.textDidEndEditingNotification, "end"),
            (UITextField.textDidChangeNotification, "change"),
            (UIResponder.keyboardWillShowNotification, "willshow"), (UIResponder.keyboardDidShowNotification, "didshow"),
            (UIResponder.keyboardWillHideNotification, "willhide"),
        ] {
            centre.addObserver(forName: name, object: nil, queue: nil) { note in
                nonisolated(unsafe) let note = note
                MainActor.assumeIsolated {
                    let field = note.object as? UITextField
                    say("\(words) \(field.map { "\(ObjectIdentifier($0).hashValue % 100000) '\($0.text ?? "")' at \(Int($0.convert($0.bounds.origin, to: nil).y))" } ?? "")")
                    hold(words)
                }
            }
        }
        if at == "steady" {
            Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in Thread.sleep(forTimeInterval: ms / 1000) }
        }
    }
}
