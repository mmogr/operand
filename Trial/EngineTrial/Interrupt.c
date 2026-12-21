#include "Interrupt.h"

#include <signal.h>
#include <stdatomic.h>

static atomic_bool asked;

static int raise_interrupt(void *unused) {
    (void)unused;
    PyErr_SetNone(PyExc_KeyboardInterrupt);
    return -1;
}

static int trace(PyObject *object, PyFrameObject *frame, int what, PyObject *argument) {
    (void)object, (void)frame, (void)what, (void)argument;
    return atomic_exchange(&asked, false) ? raise_interrupt(NULL) : 0;
}

void interrupt_arm(InterruptWay way) {
    if (way == InterruptWayTrace) {
        PyEval_SetTrace(trace, NULL);
    }
}

void interrupt_disarm(InterruptWay way) {
    if (way == InterruptWayTrace) {
        PyEval_SetTrace(NULL, NULL);
    }
}

void interrupt_send(InterruptWay way, unsigned long thread) {
    switch (way) {
    case InterruptWaySignal:
        PyErr_SetInterruptEx(SIGINT);
        break;
    case InterruptWayAsyncException: {
        // The one way that needs the interpreter's lock, so it waits for the
        // running thread to give it up.
        PyGILState_STATE state = PyGILState_Ensure();
        PyThreadState_SetAsyncExc(thread, PyExc_KeyboardInterrupt);
        PyGILState_Release(state);
        break;
    }
    case InterruptWayPendingCall:
        Py_AddPendingCall(raise_interrupt, NULL);
        break;
    case InterruptWayTrace:
        atomic_store(&asked, true);
        break;
    }
}

void interrupt_settle(void) {
    atomic_store(&asked, false);
    PyThreadState_SetAsyncExc(PyThread_get_thread_ident(), NULL);
    while (Py_MakePendingCalls() != 0 || PyErr_CheckSignals() != 0) {
        PyErr_Clear();
    }
}

bool interrupt_is_raised(void) {
    return PyErr_ExceptionMatches(PyExc_KeyboardInterrupt) != 0;
}
