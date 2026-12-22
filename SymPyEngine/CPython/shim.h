// The CPython API as SymPyEngine uses it, and the one way it stops Python
// code from another thread: PyErr_SetInterruptEx, as if SIGINT had arrived,
// which raises KeyboardInterrupt in the code running. That is not an
// Exception, so neither SymPy's `except Exception` nor the bridge's catches
// it. Log 0003 records why this way was chosen over the others CPython has.

#pragma once

#include <Python/Python.h>
#include <stdbool.h>

// From any thread, not holding the interpreter's lock: asks the Python code
// running on the interpreter's main thread to stop.
void cpython_interrupt(void);

// On the interpreter's main thread, holding its lock: drops an interrupt
// that was sent and has not landed, so it cannot stop the next call.
void cpython_settle(void);

// Holding the interpreter's lock: whether the exception set is an
// interrupt's.
bool cpython_interrupted(void);
