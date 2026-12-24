"""The engine's Python: a request in its encoded form in, a reply in its
encoded form out (Sources/EngineInterface/EngineCoding.swift). The request
is read as data and built into SymPy's objects node by node; no string is
ever read as an expression or as code, which scripts/check_bridge.sh holds.
A failure leaves as the key of a sentence, never as an exception's text or
a traceback. A request for the other forms of a family of solutions is
answered with the family alone, as it was sent. After a request that raised,
SymPy's state is put back (`state.py`); after one that ran to its end, the
record of it is kept current.
A request for the heights of a curve is `sample.py`'s, and runs none of SymPy,
and one for the points marked on it is `points.py`'s, with `solved.py` for
their exact forms and `meets.py` for where it meets another.
"""

from . import (
    build, check, coding, meets, operations, points, reals, sample, searches, sentences, solved, state, write)


def reply(data):
    """The encoded reply to the encoded request `data`. It raises nothing but
    what is not an Exception, such as the KeyboardInterrupt a cancel is."""
    operation, data = None, bytes(data)
    searches.allow()
    if data.startswith(sample.PREFIX):
        return sample.reply(data)
    if data.startswith(points.PREFIX):
        try:
            return points.reply(data, solved.put, meets.Meeting)
        finally:
            searches.allow()
    try:
        operation, expression, arguments = coding.request(data)
        checks = check.Checks(check.Points(check.SEED))
        if operation is None and coding.holds(expression, "whole-number"):
            # A family of solutions has no other form: a decimal of one
            # would be of no one member, and it is written in an order of
            # its own, which building it again would lose.
            build.build(expression)
            written = [(expression, False)]
        elif operation is None:
            # The other forms of a result's first form: one that cannot be
            # written is left out.
            first, *others = operations.forms(build.build(expression))
            written = [(write.write(first[0]), first[1])] + [
                (structure, approximate) for structure, approximate in map(_written, others) if structure is not None]
        else:
            try:
                forms = _worked(operation, expression, arguments, checks)
            except reals.TryReals as nothing:
                if nothing.raised:
                    state.restore()
                # Built again, as what was built may hold what was put back.
                checks = check.Checks(check.Points(check.SEED), over_reals=True)
                forms = _worked(operation, expression, arguments, checks)
            written = [(write.write(form), approximate) for form, approximate in forms]
        answer = coding.result(written, checks.how(), checks.remark)
        if len(answer) > coding.MAXIMUM_BYTES:
            raise sentences.Failed("too-large")
        state.keep()
        return answer
    except coding.Refused as refused:
        # Refused as the request was read or built into SymPy's objects,
        # before any operation ran: neither restore nor keep is called. What
        # making those objects leaves, such as SymPy's caches, stays, and a
        # module it loaded is dropped by a later restore, to load afresh.
        return coding.failure(refused.key)
    except sentences.Failed as failed:
        # The bridge's own answer, once SymPy's work had ended.
        state.keep()
        return coding.failure(failed.key)
    except Exception as error:  # noqa: BLE001 - every failure leaves as a key
        # SymPy raised partway, and may have left its state half done.
        state.restore()
        return coding.failure(sentences.key(error, operation))


def _worked(operation, expression, arguments, checks):
    """The forms of the result of `operation` on structures, built here.
    What Substitute puts a replacement into is built with it in place as
    well, as it would be typed, and has no value where that has none:
    SymPy, putting π/2 for x in 1/tan x, makes it 0."""
    forms = operations.work(operation, build.build(expression), [build.build(argument) for argument in arguments],
                            checks, build.as_typed(expression) if operation == "solve" else None)
    if operation == "substitute":
        # Once the operation has taken its arguments for a name and an expression.
        try:
            build.build(build.put(expression, *arguments))
        except sentences.Failed as failed:
            if failed.key in ("not-defined", "not-finite"):
                raise
        except Exception:  # noqa: BLE001 - only that it has no value is taken from the typed copy
            # As where the copy cannot be made, or SymPy will not build it.
            pass
    return forms


def _written(form):
    """A form and whether it is approximate, written; or None for a form the
    encoded form has no place for."""
    try:
        return write.write(form[0]), form[1]
    except sentences.Failed:
        return None, form[1]
