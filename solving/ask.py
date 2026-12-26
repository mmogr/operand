"""Asks a bridge for equations, one at a time in one process, as the app does:
the one file here that imports the bridge.

A request is stopped once it has taken its limit of the processor's time, so
what else the machine does moves no reply, by the interrupt a cancel is in the
app; its reply is then `late`.
"""

import json
import signal
import time

from . import text

LATE = "late"
CRASHED = "crashed"


def _stop(*_):
    raise KeyboardInterrupt


def replies(questions):
    """The reply to each question, given with its limit, as text, and the
    processor's seconds it took."""
    import bridge
    from bridge import state

    state.record()
    signal.signal(signal.SIGPROF, _stop)
    for asked, limit in questions:
        request = text.request(*text.question(asked))
        start = time.process_time()
        try:
            # Again each second after, in case the first is lost in code that
            # lets no exception out.
            signal.setitimer(signal.ITIMER_PROF, limit, 1)
            replied = json.loads(bridge.reply(request))
            signal.setitimer(signal.ITIMER_PROF, 0)
        except KeyboardInterrupt:
            signal.setitimer(signal.ITIMER_PROF, 0)
            replied = {"failed": LATE}
            state.restore()
        except Exception:  # noqa: BLE001 - the bridge lets none out, and it is counted if one is
            signal.setitimer(signal.ITIMER_PROF, 0)
            replied = {"failed": CRASHED}
            state.restore()
        yield text.reply(replied), time.process_time() - start
