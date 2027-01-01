"""The engine's Python: a request in its encoded form in, a reply in its
encoded form out (Sources/EngineInterface/EngineCoding.swift). The request
is read as data and built into SymPy's objects node by node; no string is
ever read as an expression or as code, which scripts/check_bridge.sh holds.
A failure leaves as the key of a sentence, never as an exception's text or
a traceback, and where Solve says by one how many solutions there are, it is an
answer (`cases.py`). A request for the other forms of a family of solutions is
answered with the family alone, as it was sent, and one for other solutions
by `solutions.py`. After a request that raised,
SymPy's state is put back (`state.py`); after one that ran to its end, the
record of it is kept current.
A request for the heights of a curve is `sample.py`'s, and runs none of SymPy,
and one for the points marked on it is `points.py`'s, with `solved.py` for
their exact forms and `meets.py` for where it meets another.
"""

# First, before any file of the bridge asks SymPy a fact as it loads, as
# sides.py does of its numbers: the order of the facts is fixed from here.
from . import orders  # noqa: I001 - the one import whose place matters
from . import (
    binomials, build, cases, check, coding, decide, meets, operations, points, reals, rows, sample, searches, sentences, signs,
    solutions, solved, stands, state, systems, templates, whole, write)


def reply(data):
    """The encoded reply to the encoded request `data`. It raises nothing but
    what is not an Exception, such as the KeyboardInterrupt a cancel is."""
    operation, asked, data = None, None, bytes(data)
    orders.fix()
    searches.allow()
    decide.forget()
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
        asked = operation, expression, arguments
        if operation is None and cases.is_solutions_with_numbers(expression):
            # A family of solutions has no other form: a decimal of one
            # would be of no one member, and it is written in an order of
            # its own, which building it again would lose.
            written = [(expression, False)]
        elif operation is None and (found := solutions.of(expression)) is not None:
            written = solutions.forms(found)
        elif operation is None:
            # The other forms of a result's first form: one that cannot be
            # written is left out.
            first, *others = operations.forms(build.build(expression))
            written = [(write.write(first[0], True), first[1])] + [
                (structure, approximate) for structure, approximate in map(_written, others) if structure is not None]
        else:
            unknowns = cases.unknowns(arguments[0]) if operation == "solve" and len(arguments) == 1 else None
            if len(arguments) != operations.ARGUMENTS[operation] or operation == "solve" and unknowns is None:
                # Before a template is worked out for an operation that will not run.
                raise sentences.Failed("arguments-do-not-fit")
            if operation == "solve" and unknowns[1]:
                raise sentences.Failed("cannot-solve")
            if operation == "solve" and (len(unknowns[0]) > 1 or isinstance(expression, list) and expression[0] == "system"):
                return _kept(cases.of_several(asked, *systems.solve(expression, unknowns[0], checks)))
            try:
                written, checks = _done(operation, expression, arguments, checks)
            except coding.Refused:
                raise
            except Exception as failed:  # noqa: BLE001 - raised again where the line has no decimal
                # A line of numbers with an integral that has no exact form is its decimal.
                found = None
                if operation == "simplify" and templates.holds(expression, ("integral",)) \
                        and sentences.key(failed, operation) in operations.NO_EXACT_FORM:
                    if not isinstance(failed, sentences.Failed):
                        state.restore()
                    found = operations.of_no_exact_form(expression, checks)
                if found is None:
                    raise
                written = [(write.write(found, True), not found.is_Rational)]
        if cases.letters(*asked) and checks.needs is not None and not checks.asked:
            return _kept(_in_every_case(asked, whole.Said(cases.content(written, checks.how(), checks.remark), checks.needs)))
        return _kept(cases.of_one(asked, written, checks.how(), checks.remark, checks.only_where))
    except coding.Refused as refused:
        # Refused as the request was read or built into SymPy's objects,
        # before any operation ran: neither restore nor keep is called. What
        # making those objects leaves, such as SymPy's caches, stays, and a
        # module it loaded is dropped by a later restore, to load afresh.
        return coding.failure(refused.key)
    except sentences.Failed as failed:
        # The bridge's own answer, once SymPy's work had ended.
        answer = _said(asked, failed.key, failed.needs)
        state.keep()
        return answer
    except Exception as error:  # noqa: BLE001 - every failure leaves as a key
        # SymPy raised partway, and may have left its state half done.
        state.restore()
        return _said(asked, sentences.key(error, operation))


def _kept(answer):
    """An answer, within the size a reply may be, once SymPy's work has ended."""
    if len(answer) > coding.MAXIMUM_BYTES:
        raise sentences.Failed("too-large")
    state.keep()
    return answer


def _said(asked, key, needs=None):
    """The reply that says `key`: a failure, or an answer where Solve says by it that there is no solution, or that
    every number is one, in every case of its letters."""
    key = key if asked is None else _shown(key, *asked[:2])
    if asked is None or not cases.says(asked[0], key):
        return coding.failure(key)
    return _in_every_case(asked, _sentence(key, needs)) if cases.letters(*asked) \
        else cases.of_a_sentence(asked, key)


def _shown(key, operation, expression):
    """The key of a sentence, where solve says it and it is so at every value of the names: that a line has no value is not
    shown where a power of 0 turns on one, as in x/(1 − 0^(−n))."""
    is_shown = operation != "solve" or key != "not-defined" \
        or not build.has_a_power_of_0(expression, {*cases.free_names(expression)})
    return key if is_shown else sentences.CANNOT[operation]


def _sentence(key, needs):
    """What solve says by a key that is shown. A line with no value, as 1/0 has none, has none whatever its letters are."""
    return whole.Said({"failed": key}, stands.Needs() if key == "not-defined" else needs)


def _in_every_case(asked, said):
    """The reply to an equation with letters in it, of which solve says what is `said`: that, and what it says at the other
    values of the letters (whole.py)."""
    operation, expression, arguments = asked

    def ask(there):
        # An equation with no letter left in it is under nothing.
        nothing = None if cases.letters(operation, there, arguments) else stands.Needs()
        checks = check.Checks(check.Points(check.SEED))
        decide.forget()
        try:
            written, checks = _done(operation, there, arguments, checks)
        except sentences.Failed as failed:
            if not cases.says(operation, _shown(failed.key, operation, there)):
                raise
            return _sentence(failed.key, nothing or failed.needs)
        return whole.Said(cases.content(written, checks.how(), checks.remark), None if checks.asked else nothing or checks.needs)

    found, is_whole = whole.cases(expression, said, cases.letters(*asked), ask)
    try:
        answer = cases.of_every(asked, found, is_whole)
        return answer if len(answer) <= coding.MAXIMUM_BYTES else cases.of_every(asked, found[:1], False)
    except ValueError:
        # One of the others has no place in the encoded form.
        return cases.of_every(asked, found[:1], False)


def _done(operation, expression, arguments, checks):
    """The forms of the result of `operation` on structures, written, each with whether it is approximate, and the
    checks it passed: others than `checks` where solve was asked again."""
    # Each integral, sum, product and limit inside the expression is
    # worked out here, and one that is a number is put as that
    # number typed: once, whether or not solve is asked twice.
    expression = templates.placed(
        expression, checks, operation == "approximate", operations.root_for(operation))
    try:
        forms = _worked(operation, expression, arguments, checks)
    except reals.TryReals as nothing:
        # Built again, as what was built may hold what was put back:
        # where SymPy's state was, a template that was not put as a
        # number is worked out again too, and where it was not,
        # what it came to is kept.
        if nothing.raised:
            state.restore()
            checks = check.Checks(check.Points(check.SEED), over_reals=True)
        else:
            checks = checks.over_reals_again()
        forms = _worked(operation, expression, arguments, checks)
    read = operation not in operations.OWN
    return [(write.write(form, read), approximate) for form, approximate in forms], checks


def _worked(operation, expression, arguments, checks):
    """The forms of the result of `operation` on structures, built here:
    `expression` is as templates.placed gave it. What Substitute puts a
    replacement into is built with it in place as well, as it would be
    typed, and has no value where that has none: SymPy, putting π/2 for x
    in 1/tan x, makes it 0.
    What the first working kept is kept for that copy, so a template with
    no name in it is not worked out again, and one with the replacement
    in it is worked out unless the replacement is a number past 20
    either way, or past 6 where its name stands inside a sum, a product
    or an integral (templates.is_small): 100000 for a in the integral of tᵃ is worked
    out in no time from the answer with a in it, and takes a second with
    100000 in place."""
    held = operation == "approximate"
    # How the operation is to have an odd root of what has a name in it, which its arguments have as the app
    # reads it, or as SymPy's own power for solve. Solve is given the expression as typed as well, and any
    # other operation the structure.
    root = operations.root_for(operation)
    forms = operations.work(operation, build.build(expression, held, root),
                            [build.build(argument, root=root and rows.odd_root) for argument in arguments],
                            checks, build.as_typed(expression) if operation == "solve" else expression)
    if operation == "substitute":
        # Once the operation has taken its arguments for a name and an expression.
        try:
            copy = build.put(expression, *arguments)
            if templates.is_small(arguments[1], arguments[0], expression):
                again = check.Checks(check.Points(check.SEED))
                again.worked = checks.worked
                copy = templates.placed(copy, again)
            build.build(copy)
        except sentences.Failed as failed:
            if failed.key in templates.NO_VALUE:
                raise
        except Exception:  # noqa: BLE001 - only that it has no value is taken from the typed copy
            # As where the copy cannot be made, or SymPy will not build it.
            pass
    if not checks.is_met:
        raise sentences.Failed("check-failed")
    return forms


def _written(form):
    """A form and whether it is approximate, written; or None for a form the
    encoded form has no place for."""
    try:
        return write.write(form[0], True), form[1]
    except sentences.Failed:
        return None, form[1]
