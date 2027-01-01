"""How long an answer is to read, by which the shorter of two equal forms of one is given.

It is told of the structure that is written (write.py) and not of SymPy's object, which can be the shorter and be
written the longer: 1/(2·√(1 − x²/4)) is written 2/(2·√(4 − x²)). There are two measures, and a form is shorter than
another only where it is so by one and is no longer by the other:

- the parts of the structure, each number, name, constant, function and sign of an operation being one;
- the marks it is drawn with: each digit, name and constant, each letter of a function and its two brackets, each sign
  of a sum, the line of a quotient, the sign of a root, and the two brackets of a sum that is multiplied or raised to a
  power.
"""

import sympy

from . import write
from .sentences import Failed

# What has brackets round it where it is raised to a power.
BRACKETED = ("add", "mul", "div", "pow", "exp", "sqrt", "root", "decimal", "factorial")


def of(value):
    """The parts and the marks of a SymPy object in the app's reading, or None where it has no writing."""
    try:
        return _of(write.write(value, True))[:2]
    except Failed:
        return None


def is_shorter(one, other):
    """Whether one form is shorter to read than another by one measure, and no longer by the other. A form that has no
    writing is not."""
    mine, its = of(one), of(other)
    return mine is not None and its is not None and mine != its and all(ours <= theirs for ours, theirs in zip(mine, its))


def is_as_short(one, other):
    """Whether one form is drawn with fewer marks than another, or with as many and no more parts, where the bar that a
    root has over a sum is counted as two, as brackets round it are: x(√2 + √3) has as many of those as x·√(5 + 2√6)."""
    try:
        mine, its = (_drawn(write.write(value, True)) for value in (one, other))
    except Failed:
        return False
    return mine <= its


def _drawn(structure):
    parts, marks, _ = _of(structure)
    return marks + 2 * _bars(structure), parts


def _bars(structure):
    """How many roots in a structure are of a sum."""
    if not isinstance(structure, list) or structure[0] in ("constant", "decimal"):
        return 0
    if structure[0] == "matrix":
        return sum(_bars(entry) for row in structure[1:] for entry in row)
    return (structure[0] in ("sqrt", "root") and _is_sum(structure[1])) + sum(map(_bars, structure[1:]))


def shortest(values):
    """The first of the shortest of `values` that has a writing, by its marks and then by its parts, or None."""
    found = [(length[::-1], place) for place, length in enumerate(map(of, values)) if length is not None]
    return values[min(found)[1]] if found else None


def _of(structure):
    """The parts and the marks of a structure, and whether it starts with a minus."""
    if isinstance(structure, int):
        return 1, len(str(abs(structure))) + (structure < 0), structure < 0
    if not isinstance(structure, list) or structure[0] == "constant":
        return 1, 1, False
    head, *children = structure
    if head == "decimal":
        return 1, len(str(abs(children[0]))) + 1, children[0] < 0
    if head == "matrix":
        children = [entry for row in children for entry in row]
    found = [_of(child) for child in children]
    parts, marks = 1 + sum(each[0] for each in found), sum(each[1] for each in found)
    starts = head in ("mul", "div", "add") and found[0][2]
    if head == "add":
        # A term that starts with a minus has its own sign.
        return parts, marks + sum(not each[2] for each in found[1:]), starts
    if head == "mul":
        # −1 before a product is its sign alone.
        return parts, marks - (children[0] == -1) + 2 * sum(_is_sum(child) for child in children), starts
    if head == "pow":
        return parts, marks + 2 * (not _is_plain(children[0])), False
    if head in ("sqrt", "root", "abs", "factorial", "div"):
        return parts, marks + 1 + (head == "abs"), starts
    # e to a power is drawn as that.
    return parts, marks + (1 if head == "exp" else len(head) + 2), False


def _is_sum(structure):
    return isinstance(structure, list) and structure[0] == "add"


def _is_plain(structure):
    """Whether a structure is raised to a power with no brackets round it, as x² and sin² x are."""
    return structure[0] not in BRACKETED if isinstance(structure, list) else not (isinstance(structure, int) and structure < 0)


def is_past(value, most):
    """Whether multiplying `value` out gives more than `most` terms, with none of it worked out."""
    return _terms(value, most) > most


def _terms(value, most):
    if value.is_Add:
        return sum(_terms(part, most) for part in value.args)
    if value.is_Mul:
        found = 1
        for part in value.args:
            found = min(found * _terms(part, most), most + 1)
        return found
    if value.is_Pow and value.exp.is_Integer and value.exp > 1 and value.base.is_Add:
        count = _terms(value.base, most)
        return most + 1 if value.exp > most else min(sympy.binomial(count + value.exp - 1, value.exp), most + 1)
    return 1
