"""A reply as the tests of what the bridge works out say it: of an answer of one case, its forms, how they were
checked, what is said beside them and where they hold, in the bytes a reply was written in before an answer was cases
(docs/adr/0002). Each reply is first read back as the app reads one (bridge/cases.py), and held to saying that it may
not be all there is where it holds for only some values and wherever solve is asked with another letter. The answer to a
system, or for several unknowns, was in no other bytes before, and is read back and given as it is. What an answer
says of where it holds is all given, so a test that states a reply sees each statement and name of it. solving/ask.py
reads replies by this too.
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
    found, is_whole = cases.decoded(asked, answer)
    if asked[0] == "solve" and (asked[1][0] == "system" or len(cases.unknowns(asked[2][0])[0]) > 1):
        return answer
    (case,) = found
    letters = cases.letters(*asked)
    where = case.get("where", [])
    if is_whole != (not letters and not where):
        raise AssertionError("whether it is all there is: %s" % answer)
    if "failed" in case:
        if where:
            raise AssertionError("a sentence of some values: %s" % answer)
        return coding.failure(case["failed"])
    kinds, forms = [], []
    for form in case["forms"]:
        structure, families = _of_one_family(form["expression"])
        kinds += [kind for kind in families if kind not in kinds]
        forms.append({"expression": structure, "approximate": form["approximate"]})
    if len(kinds) > 1:
        raise AssertionError("two families held to different numbers: %s" % answer)
    beside = case.get("remarks", [])
    found = {"version": coding.VERSION, "forms": forms, "checked": case["checked"]}
    if kinds + beside:
        found["remarks"] = beside[:1] + kinds if beside[:1] == [remarks.EVERY_EXCEPT] else kinds + beside
    if where:
        found["only-where"] = [one for one in where if one[0] != "some"] + [
            name for one in where if one[0] == "some" for name in one[1:]]
    return ("{%s}" % ",".join('"%s":%s' % (key, _written(key, value)) for key, value in found.items())).encode("utf-8")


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
