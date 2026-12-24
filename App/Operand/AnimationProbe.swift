import EngineHost
import EngineInterface
import SwiftUI
import ObjectiveC
import UIKit

/// What animates in the app while a system menu is open, for the probe of #366.
@MainActor enum AnimationProbe {
    private static let environment = ProcessInfo.processInfo.environment
    static var mode: String { environment["OPERAND_PROBE"] ?? "" }
    private static var seen = ""
    private static var frames = 0
    private static var link: CADisplayLink?

    static func start() {
        if mode.contains("still") { UIView.setAnimationsEnabled(false) }
        if let held = mode.split(separator: " ").first(where: { $0.hasPrefix("hitch") }).flatMap({ Double($0.dropFirst(5)) }) {
            // The main thread is held up for so many thousandths of a second, and free for 50 between.
            Timer.scheduledTimer(withTimeInterval: held / 1000 + 0.05, repeats: true) { _ in Thread.sleep(forTimeInterval: held / 1000) }
        }
        if mode.contains("tick") {
            // A change to a layer nobody sees, four times a second, so Core Animation has something to commit.
            nonisolated(unsafe) let speck = CALayer()
            speck.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
                MainActor.assumeIsolated {
                    if speck.superlayer == nil {
                        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                        scene?.windows.first?.layer.addSublayer(speck)
                    }
                    CATransaction.begin()
                    CATransaction.setDisableActions(true)
                    speck.backgroundColor = UIColor(white: speck.backgroundColor?.components?.first == 0 ? 0.01 : 0, alpha: 1).cgColor
                    CATransaction.commit()
                }
            }
        }
        guard mode.contains("dump"), let folder = environment["OPERAND_WORKSHEET_FOLDER"] else { return }
        let file = URL(filePath: folder).appending(path: "animations.txt")
        let began = Date()
        var said = ""
        Open.watch()
        Stepped.watch()
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                let now = animations() + Open.now() + Stepped.now()
                guard now != seen else { return }
                seen = now
                said += "ANIM at \(Int(Date().timeIntervalSince(began))) s\n\(now)"
                try? said.write(to: file, atomically: true, encoding: .utf8)
            }
        }
    }

    private static func animations() -> String {
        var counts: [String: Int] = [:]
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { walk(window.layer, in: "\(type(of: window))", into: &counts) }
        }
        return counts.sorted { $0.key < $1.key }.map { "ANIM   \($0.value) x \($0.key)\n" }.joined()
    }

    private static func walk(_ layer: CALayer, in window: String, into counts: inout [String: Int]) {
        for key in layer.animationKeys() ?? [] {
            guard let animation = layer.animation(forKey: key) else { continue }
            // What ties one part of the system's glass to another, and never ends.
            if "\(type(of: animation))".hasPrefix("CAMatch") { continue }
            let path = (animation as? CAPropertyAnimation)?.keyPath ?? "-"
            let owner = layer.delegate.map { "\(type(of: $0))" } ?? "\(type(of: layer))"
            let line = "\(window) \(owner) \(type(of: animation)) \(key.prefix(40)) \(path) lasts \(animation.duration) "
                + "repeats \(animation.repeatCount)/\(animation.repeatDuration) removed \(animation.isRemovedOnCompletion)"
            counts[line, default: 0] += 1
        }
        for inner in layer.sublayers ?? [] { walk(inner, in: window, into: &counts) }
    }
}

/// The toolbar's items and nothing else of the app's. With `keys`, the button 7
/// and Undo change them as a key and Undo change the app's.
struct BareMenu: View {
    @State private var canUndo = false
    @State private var canRedo = false
    private var changes: Bool { AnimationProbe.mode.contains("keys") }
    var body: some View {
        NavigationStack {
            Button("7") { (canUndo, canRedo) = (true, false) }
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Toggle(isOn: .constant(false)) { Image(systemName: "chart.xyaxis.line") }
                        Button("Variables", systemImage: "list.bullet.rectangle") {}
                        Menu("Undo", systemImage: "arrow.uturn.backward") {
                            Button("Redo", systemImage: "arrow.uturn.forward") { (canUndo, canRedo) = (true, false) }
                                .disabled(changes && !canRedo)
                        } primaryAction: {
                            (canUndo, canRedo) = (false, true)
                        }
                        .disabled(changes && !canUndo && !canRedo)
                        Menu("Worksheet menu", systemImage: "ellipsis") {
                            Button("Clear worksheet", systemImage: "trash", role: .destructive) {}.disabled(changes && !canUndo)
                            Button("Help", systemImage: "questionmark.circle") {}
                        }
                    }
                }
        }
    }
}

/// UIKit's animations that have started and not stopped, counted as XCTest counts them.
@MainActor enum Open {
    struct One { let what: String; let since: Date }
    static var open: [String: One] = [:]
    static var closed = 0

    static func now() -> String {
        open.values.sorted { $0.since < $1.since }.map { "ANIM   OPEN since \(stamp($0.since)) \($0.what)\n" }.joined()
    }
    static func stamp(_ date: Date) -> String { String(format: "%.1f", date.timeIntervalSince1970.truncatingRemainder(dividingBy: 1000)) }

    static func watch() {
        guard let state = NSClassFromString("UIViewAnimationState") else { return NSLog("ANIM no class") }
        let start = NSSelectorFromString("animationDidStart:"), stop = NSSelectorFromString("animationDidStop:finished:")
        guard let first = class_getInstanceMethod(state, start), let last = class_getInstanceMethod(state, stop) else { return }
        typealias Start = @convention(c) (AnyObject, Selector, CAAnimation?) -> Void
        typealias Stop = @convention(c) (AnyObject, Selector, CAAnimation?, ObjCBool) -> Void
        let began = unsafeBitCast(method_getImplementation(first), to: Start.self)
        let ended = unsafeBitCast(method_getImplementation(last), to: Stop.self)
        let onStart: @convention(block) (AnyObject, CAAnimation?) -> Void = { me, animation in
            MainActor.assumeIsolated {
                let path = (animation as? CAPropertyAnimation)?.keyPath ?? "-"
                let id = "\(Unmanaged.passUnretained(me).toOpaque())"
                let old = open[id]
                open[id] = One(
                    what: (old.map { $0.what + "+" } ?? "\(named(me)) \(animation.map { "\(type(of: $0)) lasts \($0.duration) repeats \($0.repeatCount)" } ?? "no animation") ") + path,
                    since: old?.since ?? Date())
                counts[id, default: 0] += 1
            }
            began(me, start, animation)
        }
        let onStop: @convention(block) (AnyObject, CAAnimation?, ObjCBool) -> Void = { me, animation, finished in
            MainActor.assumeIsolated {
                let id = "\(Unmanaged.passUnretained(me).toOpaque())"
                counts[id, default: 0] -= 1
                if counts[id, default: 0] <= 0 { open[id] = nil; counts[id] = nil }
            }
            ended(me, stop, animation, finished)
        }
        method_setImplementation(first, imp_implementationWithBlock(onStart))
        method_setImplementation(last, imp_implementationWithBlock(onStop))
    }
    static var counts: [String: Int] = [:]
    /// The name UIKit gives a block of animations, and how long it lasts and repeats.
    static func named(_ state: AnyObject) -> String {
        ["_animationID", "_duration", "_repeatCount", "_delay"].map { name in
            guard let field = class_getInstanceVariable(type(of: state), name) else { return "\(name)?" }
            if name == "_animationID" { return "\(object_getIvar(state, field) as? String ?? "unnamed")" }
            let at = Unmanaged.passUnretained(state).toOpaque().advanced(by: ivar_getOffset(field))
            let kind = ivar_getTypeEncoding(field).map { String(cString: $0) }
            return "\(name)=" + (kind == "f" ? "\(at.load(as: Float.self))" : "\(at.load(as: Double.self))")
        }.joined(separator: " ")
    }
}
