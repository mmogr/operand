"""The engine's Python: a request in its encoded form in, a reply in its
encoded form out (Sources/EngineInterface/EngineCoding.swift). The request
is read as data and built into SymPy's objects node by node; no string is
ever read as an expression or as code, which scripts/check_bridge.sh holds.
A failure leaves as the key of a sentence, never as an exception's text or
a traceback. After a request that raised, SymPy's state is put back
(`state.py`); after one that ran to its end, the record of it is kept current.
"""

from . import build, check, coding, operations, sentences, state, write


def reply(data):
    """The encoded reply to the encoded request `data`. It raises nothing but
    what is not an Exception, such as the KeyboardInterrupt a cancel is."""
    operation = None
    try:
        operation, expression, arguments = coding.request(bytes(data))
        built = build.build(expression)
        checks = check.Checks(check.Points(check.SEED))
        forms = operations.work(operation, built, [build.build(argument) for argument in arguments], checks,
                                build.as_typed(expression) if operation == "solve" else None)
        written = [(write.write(form), approximate) for form, approximate in forms]
        answer = coding.result(written, checks.how())
        if len(answer) > coding.MAXIMUM_BYTES:
            raise sentences.Failed("too-large")
        state.keep()
        return answer
    except coding.Refused:
        # Refused as the request was read or built into SymPy's objects,
        # before any operation ran: neither restore nor keep is called. What
        # making those objects leaves, such as SymPy's caches, stays, and a
        # module it loaded is dropped by a later restore, to load afresh.
        return coding.failure("could-not-do-this")
    except sentences.Failed as failed:
        # The bridge's own answer, once SymPy's work had ended.
        state.keep()
        return coding.failure(failed.key)
    except Exception as error:  # noqa: BLE001 - every failure leaves as a key
        # SymPy raised partway, and may have left its state half done.
        state.restore()
        return coding.failure(sentences.key(error, operation))
