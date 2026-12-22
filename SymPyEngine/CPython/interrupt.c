#include "shim.h"

#include <signal.h>

void cpython_interrupt(void) {
    PyErr_SetInterruptEx(SIGINT);
}

void cpython_settle(void) {
    // A signal that was tripped and not yet handled is handled here, and
    // the KeyboardInterrupt it raises is dropped.
    while (PyErr_CheckSignals() != 0) {
        PyErr_Clear();
    }
}

bool cpython_interrupted(void) {
    return PyErr_ExceptionMatches(PyExc_KeyboardInterrupt) != 0;
}
