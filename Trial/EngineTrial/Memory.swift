import Darwin

/// The process's memory as the system counts it against the app's limit, in
/// bytes.
struct Memory: Encodable {
    let footprint: Int
    let peak: Int

    static func read() -> Memory {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        precondition(status == KERN_SUCCESS, "the kernel gave no memory figures for this process")
        return Memory(footprint: Int(info.phys_footprint), peak: Int(info.ledger_phys_footprint_peak))
    }
}
