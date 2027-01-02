"""A reply as the tests of what the bridge works out say it: of its first case, the forms, how they were
checked, what is said beside them and where they hold, in the bytes a reply was written in before an answer was cases
(docs/adr/0002). Each reply is first read back as the app reads one (bridge/cases.py), and held to saying that it may
not be all there is where it is one case that holds for only some values. The answer to a system, for several unknowns
or for a matrix, was in no other bytes before, and is read back and given as it is. What a case says of where it holds is
all given, so a test that states a reply sees each statement and name of it. An equation with letters in it may have other
cases, which `each` gives and test_whole.py states. solving/ask.py reads replies by this too.
"""

import json

import bridge
from bridge import cases, coding, remarks

WHOLE = ["whole-number", 1]
IS_NOT_0 = ["ne", WHOLE, 0]


def reply(data):
    """What the bridge replies to the bytes `data`, said as above; as it is where it is no answer in cases."""
    return said(data, bridge.reply(data))


def said(data, answer):
    """The reply `answer` to the request `data`, said as above."""
    if not answer.startswith(b'{"version":%d,"cases":' % coding.VERSION):
        return answer
    asked = coding.request(bytes(data))
    if asked[0] == "solve" and (asked[1][0] == "system" or asked[2][0][0] == "matrix-of"
                                or len(cases.unknowns(asked[2][0])[0]) > 1):
        cases.decoded(asked, answer)
        return answer
    (case, *others), is_whole = each(data, answer)
    if is_whole and "only-where" in case and not others \
            or not (is_whole or "only-where" in case or cases.letters(*asked)):
        raise AssertionError("whether it is all there is: %s" % answer)
    if case == {"version": coding.VERSION, "failed": case.get("failed")}:
        return coding.failure(case["failed"])
    return ("{%s}" % ",".join('"%s":%s' % (key, _written(key, value)) for key, value in case.items())).encode("utf-8")


def each(data, answer):
    """Each case of the reply `answer` to the request `data`, decoded as said above, and whether they are all there are."""
    found, is_whole = cases.decoded(coding.request(bytes(data)), answer)
    return [_said_of(case, answer) for case in found], is_whole


def _said_of(case, answer):
    where = case.get("where", [])
    said = [one for one in where if one[0] != "some"] + [name for one in where if one[0] == "some" for name in one[1:]]
    found = {"version": coding.VERSION}
    if "failed" in case:
        found["failed"] = case["failed"]
        return {**found, "only-where": said} if said else found
    kinds, forms = [], []
    for form in case["forms"]:
        structure, families = _of_one_family(form["expression"])
        kinds += [kind for kind in families if kind not in kinds]
        forms.append({"expression": structure, "approximate": form["approximate"]})
    if len(kinds) > 1:
        raise AssertionError("two families held to different numbers: %s" % answer)
    beside = case.get("remarks", [])
    found.update(forms=forms, checked=case["checked"])
    if kinds + beside:
        found["remarks"] = beside[:1] + kinds if beside[:1] == [remarks.EVERY_EXCEPT] else kinds + beside
    return {**found, "only-where": said} if said else found


def _of_one_family(form):
    """The solutions with the constant for a family's whole number, and the kinds that say what it is."""
    solutions = form[1:] if isinstance(form, list) and form[0] == "list" else [form]
    kinds, found = [], []
    for solution in solutions:
        is_held = isinstance(solution, list) and solution[0] == "where" and solution[2:] == [IS_NOT_0]
        alone = solution[1] if is_held else solution
        found.append(_of_the_constant(alone))
        if found[-1] != alone:
            kinds.append(remarks.WHOLE_BUT_ZERO if is_held else remarks.WHOLE)
    return (["list"] + found if len(found) > 1 else found[0]), list(dict.fromkeys(kinds))


def _of_the_constant(part):
    if part == WHOLE:
        return ["constant", "whole-number"]
    if not isinstance(part, list) or part[0] in ("constant", "decimal"):
        return part
    if part[0] == "matrix":
        return ["matrix"] + [list(map(_of_the_constant, row)) for row in part[1:]]
    return part[:1] + [_of_the_constant(item) for item in part[1:]]


def _spelt(structure):
    return coding.encoded_structure(coding.structure(structure, of_an_answer=True))


def _written(key, value):
    if key == "version":
        return str(value)
    if key == "forms":
        return "[%s]" % ",".join('{"expression":%s,"approximate":%s}' % (
            _spelt(form["expression"]), json.dumps(form["approximate"])) for form in value)
    if key == "only-where":
        return "[%s]" % ",".join(map(_spelt, value))
    return json.dumps(value, separators=(",", ":"))
