"""The exact forms of the points marked on a curve. points.py proves a point
and gives its place as a decimal, as √2 is for x² − 2. Here the equation that
says what is 0 there is given to solve, which may name the point, and may take
seconds or say that it cannot.

What is 0 at a point is the curve at a root, its slope at a turning point, and
what is under the absolute value or the odd root at a corner or a cusp. Nothing
solve gives is taken on its word. A number it gives, or a member of a family
it gives, is a point's exact form only if

- it lies no further from the point's decimal than the point itself may, which
  is within a span that points.py proved holds one point of that kind, and
- what is 0 at the point, worked out part by part as the app reads it, comes to
  a number SymPy simplifies to exactly 0 there.

So it is the point, and the point keeps its kind. Its height is then what the
curve comes to at it, if that agrees with the decimal there was. One whose
height could not be told from 0 is a root as well if it comes to exactly 0, as
(x² − 2)² does at √2, and is otherwise left with no height. A point no such
number is found for stays as it was.
"""

import sympy

from . import bounds, build, check, coding, nested, operations, points, reals, remarks, roots, state, write
from .build import WHOLE_NUMBER
from .sentences import Failed

# The digits two numbers are compared to, and how near a height is held to
# its decimal, against its size.
DIGITS = 60
AGREES = sympy.Rational(1, 10 ** 28)


def put(search, found):
    """Gives each of the points `found` its exact form, where there is one."""
    answers = {}
    for point in found:
        if not point.reach:
            continue
        exact = None
        for part in _parts(_zero(search, point), search.variable):
            written = coding.encoded_structure(part)
            if written not in answers:
                answers[written] = _answers(part, search.variable)
            exact = next((number for number in _near(answers[written], point) if _is_it(search, point, number)), None)
            if exact is not None:
                break
        if exact is not None:
            _raise_height(search, point, exact)
            point.across, point.reach = exact, 0


def _zero(search, point):
    """What is 0 at the point, a SymPy value: a slope is made, and is None if
    it cannot be."""
    if point.zero is not None:
        return build.build(point.zero, root=None)
    middle = sympy.Float(point.across, points.WORKING)
    try:
        structure = signed(search.structure, search.variable, (middle - point.reach, middle + point.reach))
    except bounds.Undefined:
        return None
    slope = sympy.diff(build.build(structure, root=None), build.build(search.variable))
    return None if slope.has(sympy.Derivative, sympy.Subs) else slope


def _parts(value, variable):
    """The structures one of which is 0 where the value is: its factors with
    the variable in them, and what is under a power of one, as solve finds no
    root of (1 − 2x²)·e^(−x²) or ∛(x² − 2) whole."""
    if value is None:
        return
    name = build.build(variable)
    for factor in sympy.Mul.make_args(sympy.factor(value)):
        if isinstance(factor, sympy.Pow) and not factor.exp.has(name):
            if factor.exp.is_negative:
                continue
            factor = factor.base
        if factor.has(name):
            try:
                yield write.write(factor)
            except Failed:
                continue


def signed(structure, variable, span, numbers=bounds.Precise(points.WORKING)):
    """The structure with each absolute value written as what is under it, or
    as its negative, which it is all over the span."""
    if not isinstance(structure, list) or structure[0] in ("constant", "decimal"):
        return structure
    head, children = structure[0], [signed(child, variable, span, numbers) for child in structure[1:]]
    if head != "abs":
        return [head] + children
    low, high = bounds.Expression(children[0], variable, numbers).close(*span)[0]
    if low < 0 < high:
        raise bounds.Undefined()
    return children[0] if low >= 0 else ["mul", -1, children[0]]


def _answers(structure, variable):
    """What solve gives for the structure's being 0: numbers, and families as
    an offset and a step. None of it is checked here."""
    equation, name = ["eq", structure, 0], build.build(variable)
    for over_reals in (False, True):
        checks = check.Checks(check.Points(check.SEED), over_reals=over_reals)
        try:
            ((answer, _),) = operations.work(
                "solve", build.build(equation, root=None), [name], checks, build.as_typed(equation))
            break
        except reals.TryReals as nothing:
            if nothing.raised:
                state.restore()
        except Failed:
            return [], []
        except Exception:  # noqa: BLE001 - one point solve fails at leaves the others
            # SymPy raised partway, and may have left its state half done.
            state.restore()
            return [], []
    else:
        return [], []
    if remarks.EVERY_EXCEPT in checks.remark:
        # The numbers it gives are those that do not solve it.
        return [], []
    numbers, families = [], []
    for each in answer:
        if isinstance(each, write.Written):
            member = build.build(each.structure[2], root=None)
            offset = member.subs(WHOLE_NUMBER, 0)
            families.append((offset, sympy.expand(member.subs(WHOLE_NUMBER, 1) - offset)))
        else:
            numbers.append(each.rhs)
    return numbers, families


def _near(answers, point):
    """The numbers of the answers no further from the point's decimal than the
    point may be."""
    numbers, families = answers
    members = [sympy.expand(offset + step * sympy.Integer(round(sympy.N((point.across - offset) / step, DIGITS))))
               for offset, step in families if step.is_number and offset.is_number and step.is_nonzero]
    for number in numbers + members:
        if number.is_number and not number.has(sympy.Float) and number.is_real and roots.exact(number) \
                and abs(sympy.N(number, DIGITS) - point.across) <= point.reach:
            yield number


def _is_it(search, point, number):
    """Whether what is 0 at the point is exactly 0 at the number."""
    order = 0 if point.zero is not None else 1
    found = points.exactly(point.zero if order == 0 else search.structure, search.variable, number)
    return found is not None and found[order] is not None and check.simplified_to_zero(found[order])


def _raise_height(search, point, number):
    """Gives the point at `number` its exact height, where it has one that
    agrees with what is known of it, and says a turning point is a root if
    that is 0."""
    if "root" in point.kinds:
        return
    each = (points.exactly(curve, search.variable, number) for curve in search.curves)
    found = next((values for values in each if values is not None), None)
    if found is None:
        return
    height = nested.plain(sympy.simplify(found[0]))
    if point.height is None:
        if height == 0:
            point.kinds = point.kinds if "intersection" in point.kinds else ["root"] + point.kinds
            point.height = height
    elif not height.has(sympy.Float) and roots.exact(height) \
            and abs(sympy.N(height, DIGITS) - point.height) <= AGREES * abs(point.height):
        point.height = height
