"""The engine's Python: a request in its encoded form in, a reply in its
encoded form out (Sources/EngineInterface/EngineCoding.swift). The request
is read as data and built into SymPy's objects node by node; no string is
ever read as an expression or as code, which scripts/check_bridge.sh holds.
A failure leaves as the key of a sentence, never as an exception's text or
a traceback.
"""

from . import build, coding, operations, sentences, write


def reply(data):
    """The encoded reply to the encoded request `data`. It raises nothing but
    what is not an Exception, such as the KeyboardInterrupt a cancel is."""
    operation = None
    try:
        operation, expression, arguments = coding.request(bytes(data))
        built = build.build(expression)
        forms, checked = operations.work(operation, built, [build.build(argument) for argument in arguments])
        written = [(write.write(form), approximate) for form, approximate in forms]
        answer = coding.result(written, checked)
        if len(answer) > coding.MAXIMUM_BYTES:
            raise sentences.Failed("too-large")
        return answer
    except coding.Refused:
        return coding.failure("could-not-do-this")
    except Exception as error:  # noqa: BLE001 - every failure leaves as a key
        return coding.failure(sentences.key(error, operation))
