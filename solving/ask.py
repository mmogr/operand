"""Asks a bridge for equations, one at a time in one process, as the app does:
the one file here that imports the bridge.

A request is stopped once it has taken its limit of the processor's time, so
what else the machine does moves no reply, by the interrupt a cancel is in the
app; its reply is then `late`.

Solve's own method (the bridge's inner.py) is asked too, by itself, for why it
declines an equation, as a reply gives no more than a sentence. That is after
every reply, so that it moves the time of none.
"""

import json
import signal
import time
from collections import namedtuple

from . import cases, text

LATE = "late"
CRASHED = "crashed"
# In the place of a reason: the method does not decline, and the bridge asked
# has no such method.
FINDS, NO_METHOD = "", "no method"
Used = namedtuple("Used", "read forget most candidates is_left_out is_root every verdict unforeseen "
                          "Declined NeedsReal TooLarge WrongRow")


def _stop(*_):
    raise KeyboardInterrupt


def _limited(work, limit, state):
    """What `work` returns, or LATE or CRASHED, and the processor's seconds."""
    start = time.process_time()
    try:
        # Again each second after, in case the first is lost in code that lets
        # no exception out.
        signal.setitimer(signal.ITIMER_PROF, limit, 1)
        found = work()
        signal.setitimer(signal.ITIMER_PROF, 0)
    except KeyboardInterrupt:
        signal.setitimer(signal.ITIMER_PROF, 0)
        found = LATE
        state.restore()
    except Exception:  # noqa: BLE001 - the bridge lets none out, and it is counted if one is
        signal.setitimer(signal.ITIMER_PROF, 0)
        found = CRASHED
        state.restore()
    return found, time.process_time() - start


def replies(questions):
    """The reply to each question, given with its limit, as text, the
    processor's seconds it took, and what the method raised that it was not
    written for, by name."""
    import bridge
    from bridge import coding, state
    said = _reader()

    state.record()
    signal.signal(signal.SIGPROF, _stop)
    method = _method()
    for asked, limit in questions:
        # A bridge asked beside this one may read another version of the encoded form.
        request = text.request(*text.question(asked), coding.VERSION)
        found, seconds = _limited(lambda: said(request, bridge.reply(request)), limit, state)
        yield "! " + found if found in (LATE, CRASHED) else found, seconds, _unforeseen(method)


def of_systems(questions, limit):
    """The reply to each question, a structure and the unknowns it is asked for, as its bytes in text, and the
    processor's seconds it took: LATE where that is past `limit`, and CRASHED where the bridge lets an exception out."""
    import bridge
    from bridge import coding, state

    state.record()
    signal.signal(signal.SIGPROF, _stop)
    for asked, unknowns in questions:
        argument = unknowns if unknowns[0] == "matrix-of" else ["list", *unknowns] if len(unknowns) > 1 else unknowns[0]
        request = text.request(asked, argument, coding.VERSION)
        found, seconds = _limited(lambda: bridge.reply(request).decode("utf-8"), limit, state)
        yield found, seconds


def _reader():
    """What gives the text of a reply to a request (cases.py), as the bridge asked writes replies."""
    try:
        from bridge.tests.replies import each
    except ImportError:
        # A bridge from before an answer was several cases says one as `text` has it, or with its own reader.
        try:
            from bridge.tests.replies import said
        except ImportError:
            def said(_, answer):
                return answer
        return lambda request, answer: text.reply(json.loads(said(request, answer)))

    def read(request, answer):
        if b'"cases"' not in answer[:30]:
            return text.reply(json.loads(answer))
        return cases.written(*each(request, answer))
    return read


def reasons(questions):
    """Why the method declines each question, given with its limit, asked once
    the replies are: FINDS where it does not, and NO_METHOD of a bridge that has
    none; and what it raised that it was not written for, by name."""
    from bridge import state

    method = _method()
    if method is not None:
        from bridge import coding
    for asked, limit in questions:
        if method is None:
            yield NO_METHOD, ""
            continue
        why = _limited(lambda: _declines(method, text.request(*text.question(asked), coding.VERSION)), limit, state)[0]
        yield why, _unforeseen(method)


def _method():
    """All that is used of the method the bridge has of its own, by the names it
    has there and nowhere else here; or None of a bridge that has none."""
    try:
        from bridge import build, coding, decide, inner, limits, rows, sizes, stands
        every = stands.every
    except (ImportError, AttributeError):
        return None

    def read(request):
        _, equation, (name,) = coding.request(request)
        return build.as_typed(equation), build.build(name)

    return Used(
        read=read, forget=decide.forget, most=limits.MOST_CANDIDATES,
        candidates=lambda typed, variable, real: inner.Method(variable, real).solutions(typed),
        is_left_out=lambda candidate: inner.LEFT_OUT in candidate.path,
        is_root=stands.is_root, every=every, verdict=stands.verdict, unforeseen=stands.UNFORESEEN,
        Declined=rows.Declined, NeedsReal=rows.NeedsReal, TooLarge=sizes.TooLarge, WrongRow=stands.WrongRow)


def _unforeseen(method):
    """What the method raised since this was last asked, each name once."""
    if method is None:
        return ""
    found = " ".join(dict.fromkeys(method.unforeseen))
    method.unforeseen.clear()
    return found


def _declines(method, request):
    """Why the method, asked by itself for every solution of the equation of a
    request, does not have them all, in its own words where it gives them."""
    typed, variable = method.read(request)
    method.forget()
    try:
        for real in (False, True):
            try:
                return _of_candidates(method, typed, variable, real)
            except method.NeedsReal:
                continue
        return "solutions with no end"
    except method.Declined as declined:
        return str(declined)
    except method.TooLarge:
        return "a number too large to make"
    except method.WrongRow:
        return "a row is shown to be wrong"
    except Exception as error:
        method.unforeseen.append(type(error).__name__)
        raise
    finally:
        method.forget()


def _of_candidates(method, typed, variable, real):
    """Why the method cannot say what each of its candidates is, or FINDS."""
    found, why = False, FINDS
    if typed.free_symbols != {variable}:
        # With another name in it the method says itself why it does not have every solution.
        method.every(typed, variable, real)
        return FINDS
    for count, candidate in enumerate(method.candidates(typed, variable, real)):
        if count >= method.most:
            return "too many candidates"
        if method.is_left_out(candidate):
            continue
        is_one = method.is_root(typed, variable, candidate, real)
        found = found or is_one is True
        why = why or ("whether a candidate is a solution is not shown" if is_one is None else FINDS)
    if not (found or why):
        # What a range left out is held to the equation there.
        method.verdict(typed, variable, real)
    return why
