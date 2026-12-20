// The ways CPython 3.15 gives of interrupting Python code from another
// thread, each raising KeyboardInterrupt in it. That is not an Exception, so
// SymPy's `except Exception` does not catch it.

#pragma once

#include <Python/Python.h>
#include <stdbool.h>

enum __attribute__((enum_extensibility(closed))) InterruptWay : int {
    // PyErr_SetInterruptEx: as if SIGINT had arrived.
    InterruptWaySignal,
    // PyThreadState_SetAsyncExc: an exception left for one thread.
    InterruptWayAsyncException,
    // Py_AddPendingCall: a call left for the interpreter's main thread.
    InterruptWayPendingCall,
    // PyEval_SetTrace: a function run on each line, which reads a flag.
    InterruptWayTrace,
};
typedef enum InterruptWay InterruptWay;

// On the thread to be interrupted, holding the interpreter's lock, before and
// after what it runs. Only the trace function needs either.
void interrupt_arm(InterruptWay way);
void interrupt_disarm(InterruptWay way);

// From any other thread, not holding the interpreter's lock. <thread> is the
// running thread's PyThread_get_thread_ident.
void interrupt_send(InterruptWay way, unsigned long thread);

// On the thread that ran, holding the interpreter's lock: drops an interrupt
// that was sent and has not landed, so it cannot land in the next request.
void interrupt_settle(void);

// Whether the exception that is set is an interrupt's.
bool interrupt_is_raised(void);
