import Darwin
import MachO
import ObjectiveC
import UIKit

/// What UIKit's in-process animator steps on each frame, for the probe of #366:
/// its manager is caught as its display link fires, and the memory its entries
/// hold is followed to the first layers and views.
@MainActor enum Stepped {
    private static var managers: [UnsafeMutableRawPointer: Int] = [:]
    private static var classes: Set<UnsafeRawPointer> = []

    static func watch() {
        guard let manager = NSClassFromString("AnimationKit.InProcessAnimationManager") else { return NSLog("STEP no class") }
        let fire = NSSelectorFromString("displayLinkFire:")
        guard let method = class_getInstanceMethod(manager, fire) else { return NSLog("STEP no method") }
        typealias Fire = @convention(c) (UnsafeMutableRawPointer, Selector, UnsafeMutableRawPointer?) -> Void
        let was = unsafeBitCast(method_getImplementation(method), to: Fire.self)
        let now: @convention(block) (UnsafeMutableRawPointer, UnsafeMutableRawPointer?) -> Void = { me, link in
            if Thread.isMainThread { MainActor.assumeIsolated { step(me) } }
            was(me, fire, link)
        }
        method_setImplementation(method, imp_implementationWithBlock(now))
        var count: UInt32 = 0
        if let all = objc_copyClassList(&count) {
            let raw = UnsafeRawPointer(all)
            for index in 0..<Int(count) {
                if let one = raw.load(fromByteOffset: index * 8, as: UnsafeRawPointer?.self) { classes.insert(one) }
            }
        }
    }

    private static var last: [String: Int] = [:]
    private static var looks = 0

    /// One frame of `manager`, whose entries are read on every tenth.
    private static func step(_ manager: UnsafeMutableRawPointer) {
        managers[manager, default: 0] += 1
        guard managers[manager, default: 0] % 10 == 1, let kind = NSClassFromString("AnimationKit.InProcessAnimationManager") else { return }
        looks += 1
        for name in ["entries", "newlyAddedEntries"] {
            guard let field = class_getInstanceVariable(kind, name) else { last["no \(name)"] = 1; continue }
            for one in entries(from: manager.load(fromByteOffset: ivar_getOffset(field), as: UInt.self)) { last[name + " " + one, default: 0] += 1 }
        }
    }

    /// What was stepped since the last look, once for each kind.
    static func now() -> String {
        guard looks > 0 else { return "" }
        defer { (last, looks, values) = ([:], 0, [:]) }
        return "STEP   stepping, \(last.values.reduce(0, +)) entries in all\n" + last.sorted { $0.key < $1.key }.map { "STEP     \($0.value) x \($0.key)\n" }.joined()
            + values.sorted { $0.key < $1.key }.map { "STEP     holds \($0.value.joined(separator: " ")) for \($0.key.prefix(80))\n" }.joined()
    }

    private static func heap(_ word: UInt) -> UnsafeRawPointer? {
        let bits = word & 0x0000_7FFF_FFFF_FFF8
        guard bits > 0x1_0000_0000, let at = UnsafeRawPointer(bitPattern: bits), malloc_size(at) > 0 else { return nil }
        return at
    }

    private static func kind(_ at: UnsafeRawPointer) -> AnyClass? {
        let isa = at.load(as: UInt.self) & 0x0000_7FFF_FFFF_FFF8
        guard let pointer = UnsafeRawPointer(bitPattern: isa) else { return nil }
        if classes.contains(pointer) { return unsafeBitCast(pointer, to: AnyClass.self) }
        return nil
    }

    /// The tick entries reached from `word`, each with what it holds.
    private static func entries(from word: UInt) -> [String] {
        var said: [String] = [], seen: Set<UnsafeRawPointer> = [], next = [word]
        for _ in 0..<4 {
            var after: [UInt] = []
            for word in next {
                guard let at = heap(word), seen.insert(at).inserted else { continue }
                if let kind = kind(at), "\(kind)".contains("TickEntry") { said.append(held(by: at)) } else { after += words(at) }
            }
            next = after
        }
        return said
    }

    private static func words(_ at: UnsafeRawPointer) -> [UInt] {
        (0..<min(malloc_size(at) / 8, 256)).map { at.load(fromByteOffset: $0 * 8, as: UInt.self) }
    }

    private static func held(by entry: UnsafeRawPointer) -> String {
        var seen: Set<UnsafeRawPointer> = [entry], next = words(entry), said: [String] = [], code: [String] = [], names: [String] = []
        var numbers: [String] = []
        for depth in 1...7 where seen.count < 3000 {
            var after: [UInt] = []
            for word in next {
                guard let at = heap(word) else {
                    if depth < 5, let place = function(word), !code.contains(place) { code.append(place) }
                    continue
                }
                guard seen.insert(at).inserted else { continue }
                guard let kind = kind(at) else {
                    after += words(at)
                    numbers += doubles(at)
                    continue
                }
                if isKind(kind, CALayer.self) {
                    said.append("[\(depth)] " + describe(Unmanaged<CALayer>.fromOpaque(at).takeUnretainedValue()))
                } else if isKind(kind, UIView.self) {
                    said.append("[\(depth)] view " + describe(Unmanaged<UIView>.fromOpaque(at).takeUnretainedValue().layer))
                } else {
                    let name = NSStringFromClass(kind)
                    if !names.contains(name) { names.append(name) }
                    if name.contains("AnimationManager") || name.hasPrefix("OS_") || name.hasPrefix("CADisplay") { continue }
                    if name.contains("Propert") || name.contains("Anim") { numbers += doubles(at) }
                    if !name.hasPrefix("UI") || name.contains("Anim") { after += words(at) }
                }
            }
            next = after
        }
        values[said.first ?? names.joined(separator: ","), default: []] = Array(numbers.prefix(24))
        return "entry: " + said.prefix(6).joined(separator: " AND ") + " | through " + names.prefix(14).joined(separator: ",") + " | code " + code.prefix(10).joined(separator: ",")
    }

    private static var values: [String: [String]] = [:]

    /// What in `at` reads as a number an animation would hold.
    private static func doubles(_ at: UnsafeRawPointer) -> [String] {
        words(at).compactMap { word in
            let number = Double(bitPattern: UInt64(word))
            return number.isFinite && abs(number) < 5000 && abs(number) > 1e-12 ? String(format: "%.6g", number) : nil
        }
    }

    private static func isKind(_ kind: AnyClass, _ of: AnyClass) -> Bool {
        var at: AnyClass? = kind
        while let now = at { if now == of { return true }; at = class_getSuperclass(now) }
        return false
    }

    private static func function(_ word: UInt) -> String? {
        var about = Dl_info()
        let bits = word & 0x0000_7FFF_FFFF_FFFF
        guard bits > 0x1_0000_0000, let at = UnsafeRawPointer(bitPattern: bits), dladdr(at, &about) != 0, let file = about.dli_fname, let base = about.dli_fbase else { return nil }
        let image = String(cString: file).split(separator: "/").last ?? ""
        let near = about.dli_sname.map { String(cString: $0).prefix(70) } ?? ""
        return "\(image)+0x\(String(UInt(bitPattern: at) - UInt(bitPattern: base), radix: 16))(\(near))"
    }

    private static func describe(_ layer: CALayer) -> String {
        var owners: [String] = [], at: CALayer? = layer, label = ""
        while let now = at {
            if let view = now.delegate as? UIView {
                let name = "\(type(of: view))".prefix(60)
                if owners.last.map({ $0 != name }) ?? true { owners.append(String(name)) }
                if label.isEmpty, let said = view.accessibilityLabel { label = said }
            }
            at = now.superlayer
        }
        let box = layer.superlayer.map { _ in layer.convert(layer.bounds, to: nil).integral } ?? layer.frame
        return "\(type(of: layer)) \(layer.name ?? "") at \(Int(box.minX)),\(Int(box.minY)) \(Int(box.width))x\(Int(box.height)) label '\(label)' in " + (owners.isEmpty ? "no window" : owners.prefix(9).joined(separator: "<"))
    }
}
