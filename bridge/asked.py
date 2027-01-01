"""What an expression typed in a system asks of the letters in it: what is not to be 0 for it to have a value (`of`), and
what a template in it asks (`of_the_open`).

An integral, a sum, a product, a limit or a derivative with a letter in it that it does not run over is open: ∫₀¹ at dt is,
and ∫₁² 1/a da is not. What an open one comes to is used as solve uses it in one equation, and holds of a letter in general:
what it is at one number is not shown. So nothing is said for sure of where such a letter is a number (systems.py). What it
comes to, and its line where what it runs over is at an end, or at each term of a sum, are asked what they divide by, and
where that is 0 is left to the others that are not given: the limit of t/(t + a) at 0 is 0 where a is not.
"""

import sympy

from . import build, cases, decide, rows, templates
from .sentences import Failed

# How many terms of a sum are asked one by one, and not the first and the last alone.
HEADS, MOST_TERMS = (*templates.VALUED, "derivative"), 50
# The function of what is in each of these that is 0 only where it has no value there.
NO_VALUE_AT = {sympy.log: lambda inside: inside, sympy.atanh: lambda inside: 1 - inside ** 2}


def of(typed):
    """What each part of an expression asks not to be 0, and whether it is sure that there is no value where it is. 0 to the
    power of 0 is 1, and to that of a letter is not told. What is inside a template is not asked."""
    parts = sympy.preorder_traversal(typed)
    for part in parts:
        if isinstance(part, build.TEMPLATES):
            parts.skip()
        elif part.is_Pow:
            with sympy.evaluate(True):
                exponent = part.exp if part.exp.has(*build.TEMPLATES) else part.exp.doit()
            if not exponent.is_nonnegative:
                yield part.base, bool(exponent.is_negative)
        elif isinstance(part, tuple(NO_VALUE_AT)):
            yield NO_VALUE_AT[type(part)](part.args[0]), True
        elif isinstance(part, sympy.Function):
            if type(part) not in rows.RECORDS and part.free_symbols:
                # Nothing says where it has a value, as of a function that is named alone.
                raise Failed("cannot-solve")
            if rows.record(type(part)).divides:
                yield rows.record(type(part)).divides(*part.args), True


def open_in(structure):
    """The templates in a structure with a letter in them that they do not run over, each that is in no other."""
    if not templates.holds(structure, HEADS):
        return []
    if structure[0] in HEADS:
        return [structure] if cases.free_names(structure) else []
    parts = structure[1:] if structure[0] != "matrix" else [entry for row in structure[1:] for entry in row]
    return [found for part in parts for found in open_in(part)]


def of_the_open(template, checks):
    """What an open template asks of its letters as it is typed, where each may be 0 and it still have a value. Failed where
    it is a limit, or goes on without end, and has a letter that neither this nor what it comes to has: t²/(at + t²) is 0
    at 0, and 1 where a is 0, with nothing in the 0 to show it."""
    head, body, name, *ends = template
    built = build.build(template)
    if head == "integral" and not ends or any(map(open_in, (body, *ends))) or built.has(sympy.I):
        # An antiderivative is of a letter, and is no number at one. Of an open one inside another nothing is told, and that
        # of 1/(t + ia) from 0 to 1 is found with a logarithm that is another where a is below 0.
        raise Failed("cannot-solve")
    places, is_a_sum = [end for end in ends if build.build(end) not in build.INFINITIES], head in ("sum", "product")
    if is_a_sum and cases.free_names(["list", *ends]):
        # A sum has a value where its ends are whole numbers.
        raise Failed("cannot-solve")
    is_endless = head.startswith("limit") or len(places) < len(ends)
    if is_a_sum and all(isinstance(end, int) for end in ends) and ends[1] - ends[0] < MOST_TERMS:
        places = range(ends[0], ends[1] + 1)
    lines = [build.put(body, name, place) for place in places] if ends else [body]
    with sympy.evaluate(True):
        found = [build.as_read(templates.settle(value, checks).doit()) for line in (*lines, *ends) for value, _ in of(build.as_typed(line))]
    found = [value for value in found if decide.is_zero(value) is not True]
    if is_endless:
        shown = set().union(*(value.free_symbols for value in [*found, templates.settle(built, checks)]))
        if any(sympy.Symbol(str(letter)) not in shown for letter in cases.free_names(template)):
            raise Failed("cannot-solve")
    return found
