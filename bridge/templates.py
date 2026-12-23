"""Works out the templates a request holds, innermost first, before its
operation runs: a derivative, an integral, a sum, a product and a limit,
which build.py builds held back. Each is worked out, or the request says in
a sentence why it is not, so an integral, a sum, a product or a limit SymPy
could not do is never given as though it were an answer.

- An integral SymPy hands back undone says no-antiderivative. An
  indefinite integral's antiderivative is differentiated and compared with
  the integrand (check.py). A definite integral whose value is infinite or
  undefined, or only bounded, as for sin x from 0 to infinity or 1/(x − 1)
  from 0 to 2, says does-not-converge.
- A sum or a product whose value is infinite or undefined says
  does-not-converge, as does a sum SymPy leaves undone and finds does not
  converge; any other left undone says could-not-do-this.
- A limit is taken from both sides, or from the left or the right when it
  is asked for from one (build.OneSided). From one side, from both at a
  target with two sides, and towards an infinity, it is worked out side by
  side and given only when the body's values bear it out (sides.py): sides
  shown to differ, as for 1/x at 0, and a body shown to swing, as sin(1/x)
  at 0, say limit-does-not-exist, and what is not shown either way says
  could-not-do-this. A real infinity, as for 1/x² at 0, or for 1/x at 0
  from the right, is given as the limit. At a target off the real line the
  limit is given as SymPy gives it: one it hands back undone says
  could-not-do-this, and a complex infinity or bounds say
  limit-does-not-exist.
"""

import sympy

from . import sides
from .build import OneSided
from .sentences import Failed

TEMPLATES = (sympy.Derivative, sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit)
# What SymPy gives for a value that is infinite, undefined or only bounded.
_NO_VALUE = (sympy.S.Infinity, sympy.S.NegativeInfinity, sympy.zoo, sympy.nan)


def _no_value(value):
    return value in _NO_VALUE or value.has(sympy.AccumBounds)


def _integral(template, checks):
    found = template.doit()
    if found.has(sympy.Integral):
        raise Failed("no-antiderivative")
    if len(template.limits[0]) == 1:
        return checks.antiderivative(found, template.function, template.limits[0][0])
    if _no_value(found):
        raise Failed("does-not-converge")
    return found


def _sum_or_product(template):
    found = template.doit()
    if found.has(sympy.Sum, sympy.Product):
        if isinstance(template, sympy.Sum) and template.is_convergent() is sympy.S.false:
            raise Failed("does-not-converge")
        raise Failed("could-not-do-this")
    if _no_value(found):
        raise Failed("does-not-converge")
    return found


def _limit(template):
    # By what was asked for: SymPy holds a side for some limits from both.
    target = template.args[2]
    if isinstance(template, OneSided) or target in (sympy.oo, -sympy.oo):
        return sides.held(template)
    if sides.applies(target):
        return sides.both(template)
    try:
        found = template.doit()
    except ValueError:
        # SymPy's way of saying the two sides disagree.
        raise Failed("limit-does-not-exist") from None
    if found.has(sympy.Limit):
        raise Failed("could-not-do-this")
    if found is sympy.zoo or found is sympy.nan or found.has(sympy.AccumBounds):
        raise Failed("limit-does-not-exist")
    return found


def _work(template, checks):
    if isinstance(template, sympy.Integral):
        return _integral(template, checks)
    if isinstance(template, (sympy.Sum, sympy.Product)):
        return _sum_or_product(template)
    if isinstance(template, sympy.Limit):
        return _limit(template)
    return template.doit()


def settle(value, checks):
    """`value` with each template in it worked out, innermost first, each
    antiderivative checked and recorded in `checks`; or Failed with the key
    of the sentence that says why one is not."""
    if not isinstance(value, sympy.Basic):
        return value
    return value.replace(lambda part: isinstance(part, TEMPLATES), lambda part: _work(part, checks))
