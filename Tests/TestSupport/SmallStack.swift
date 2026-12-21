import Foundation

/// Runs work on a thread of its own with a 512 KB stack, the size of a
/// phone's secondary thread, and waits for it. A stack that overflows ends
/// the test run.
public enum SmallStack {
    final class Box: @unchecked Sendable {
        var value = false
    }

    public static func run(_ work: @escaping @Sendable () -> Bool) -> Bool {
        let box = Box()
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            box.value = work()
            done.signal()
        }
        thread.stackSize = 512 * 1_024
        thread.start()
        done.wait()
        return box.value
    }
}
