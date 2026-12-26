"""Equations of the class ADR 0012 gives, composed at random from its
grammar: the outer quotient of polynomials, the function round the variable,
what is inside it and how deep, and the numbers, none of them chosen to come
out well. No written form has a part in it; `forms.py` holds those.

A seed gives the same equations each time. An equation is text (`text.py`).
"""

import random

from . import text
from .values import has

NAMES = "abckmpq"
FRACTIONS = ("1/2", "1/3", "2/3", "3/4", "5/2", "7/3", "1/5", "9/4")
DECIMALS = ("0.5", "1.5", "2.5", "0.25", "1.05", "0.08", "12.5", "0.3")
CONSTANTS = ("π", "ℯ", "sqrt(2)", "ln(2)", "sqrt(3)", "π/2", "2*π", "sqrt(5)")
BASES = ("2", "3", "10", "5", "1.5", "0.5", "(1/2)")
LINES = ("{v}", "{v}", "{a}*{v}", "{v} + {b}", "{a}*{v} + {b}", "{v}/{a}", "{b} - {v}", "({v} + {b})/{a}", "{v} - {b}")
CURVES = ("{v}^2 + {b}", "{v}^2 - {b}", "{v}^2 - {a}*{v}", "{v}^2 + {a}*{v} + {b}", "{v}^3", "1/{v}", "{a}/({v} + {b})")
ROOTS = ("sqrt({u})",) * 4 + ("root({u}, 3)", "root({u}, 4)", "({u})^(3/2)", "({u})^(2/3)", "({u})^(1/3)",
                                  "({u})^(-1/2)")
POWERS = ("ℯ^({u})",) * 4 + ("{base}^({u})",) * 3 + ("10^({u})",)
LOGARITHMS = ("ln({u})",) * 5 + ("log({u})",) * 2
INVERSES = tuple(name + "({u})" for name in ("asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh"))
WAVES = tuple(name + "({u})" for name in ("sin", "cos", "tan", "sec", "csc", "cot"))
PIECES = ROOTS + POWERS + LOGARITHMS + ("abs({u})",) * 3 + INVERSES
# With other names, a power to a name too.
NAMED = PIECES + ("({u})^{name}",) * 3
ROUND = ("({u}) + {a}", "{a}*({u})", "({u}) - {a}", "{a}*({u}) + {b}", "({u})^2")
OUTER = ("{g} = {c}",) * 4 + ("{a}*{g} + {b} = {c}",) * 3 + (
    "{a}/{g} = {c}", "({g} + {b})^2 = {c}", "({g} - {b})^{n} = {c}", "{g}^2 + {b}*{g} + {c} = 0",
    "{g}^2 - {a}*{g} = {c}",
    "({a}*{g} + {b})/({g} + {d}) = {c}", "{g}^2 = {a}*{g}", "{g}^{n} = {c}", "({g} - {a})*({g} + {b}) = {c}",
    "{c} = {a} - {b}*{g}", "1/({g} + {b}) = {c}", "{g}^3 + {b}*{g} = {c}")


class Draw:
    """The numbers and names of one equation: a number has the chance `named`
    to be a name instead."""

    def __init__(self, draws, named):
        self.draws, self.named, self.used = draws, named, []

    def one(self, items):
        return self.draws.choice(items)

    def number(self, signed=True):
        """A number as one is typed: mostly small and whole, sometimes a
        fraction, a decimal or a constant."""
        chance = self.draws.random()
        if chance < .6:
            found = str(self.draws.randint(1, 9))
        else:
            found = self.one(FRACTIONS if chance < .75 else DECIMALS if chance < .87 else CONSTANTS)
        if signed and self.draws.random() < .25:
            return "(-%s)" % found
        return "(%s)" % found if "/" in found or "*" in found else found

    def name(self):
        """A name: now and then one that is there already."""
        free = [name for name in NAMES if name not in self.used] or self.used
        found = self.one(self.used if self.used and self.draws.random() < .25 else free)
        if found not in self.used:
            self.used.append(found)
        return found

    def coefficient(self, signed=True):
        return self.name() if self.draws.random() < self.named else self.number(signed)

    def filled(self, form, **given):
        """A form with a number or a name in each place not given: those that
        multiply, a, b and d, are above 0 as they are typed."""
        for place in "abd":
            if "{%s}" % place in form:
                given.setdefault(place, self.coefficient(signed=False))
        if "{c}" in form:
            given.setdefault("c", self.coefficient())
        if "{n}" in form:
            given.setdefault("n", self.one((2, 3, 3, 4, 5, 6)))
        return form.format(**given)

    def inside(self):
        """A polynomial in x, or a quotient."""
        return self.filled(self.one(LINES if self.draws.random() < .75 else CURVES), v="x")

    def line(self):
        return self.filled(self.one(LINES), v="x")

    def piece(self, depth=1, kinds=None):
        """A function of x, `depth` of them one in another."""
        inside = self.inside() if depth == 1 else self.piece(depth - 1, kinds)
        if depth > 1 and self.draws.random() < .5:
            inside = self.filled(self.one(ROUND), u=inside)
        form = self.one(kinds or (NAMED if self.named else PIECES))
        given = {"u": inside}
        if "{base}" in form:
            given["base"] = self.name() if self.named and self.draws.random() < .4 else self.one(BASES)
        if "{name}" in form:
            given["name"] = self.name()
        return form.format(**given)


def one_piece(draw, depths=(1,), kinds=None):
    piece = draw.piece(draw.one(depths), kinds)
    return draw.filled(draw.one(OUTER), g="(%s)" % piece if "^" in piece else piece)


def waves(draw):
    return one_piece(draw, kinds=WAVES)


def one_in_another(draw):
    return one_piece(draw, (2, 2, 3))


def _logarithms(draw):
    """A sum of logarithms, with whole numbers and halves before them."""
    kind = draw.one(("ln", "ln", "ln", "log"))
    terms = []
    for _ in range(draw.one((2, 2, 2, 3))):
        by = draw.one(("", "", "", "-", "-", "2*", "(1/2)*", "3*", "(-2)*"))
        terms.append("%s%s(%s)" % (by, kind, draw.inside()))
    levels = ("ln({a})", "{c}", "0", "ln({a}) + ln({b})", "1") if kind == "ln" else ("1", "2", "0", "log({a})")
    level = draw.filled(draw.one(levels))
    return " + ".join(terms).replace("+ -", "- ") + " = " + level


def _powers(draw):
    """Several powers of one base, or one each of two."""
    base = draw.one(("ℯ", "ℯ", "2", "3", "10", "5", "1.5", "(1/2)"))
    chance = draw.draws.random()
    if chance < .55:
        times = draw.draws.sample((1, 2, 3, -1, -2), draw.one((2, 2, 3)))
        terms = ["%s*%s^(%s)" % (draw.coefficient(), base, "x" if by == 1 else "%d*x" % by) for by in times]
        return " + ".join(terms) + " = " + draw.coefficient()
    if chance < .8:
        other = draw.one([one for one in ("2", "3", "5", "10", "ℯ") if one != base])
        exponent = draw.one(("x", "x - 1", "x + 1", "2*x", "x/2", "1 - x"))
        return draw.filled("{a}*%s^x = {b}*%s^(%s)" % (base, other, exponent))
    if chance < .9:
        by = draw.draws.randint(1, 3), draw.draws.randint(1, 3)
        return draw.filled("%s^(x + %d) + %s^(x - %d) = {c}" % (base, by[0], base, by[1]))
    return draw.filled("(%s^x + {c})^2 = {a}*%s^x" % (base, base))


def _roots(draw):
    """Roots with x outside them, or several."""
    chance = draw.draws.random()
    if chance < .3:
        other = draw.one(("{a}*x + {b}", "x - {b}", "x", "{b} - x", "{a}*x"))
        return "sqrt(%s) = %s" % (draw.inside(), draw.filled(other))
    if chance < .65:
        return draw.filled("sqrt(%s) %s sqrt(%s) = {c}" % (draw.inside(), draw.one("+-"), draw.line()))
    if chance < .8:
        high, low = draw.one((("x", "sqrt(x)"), ("x^(2/3)", "x^(1/3)"), ("sqrt(x)", "x^(1/4)")))
        return "%s + %s*%s = %s" % (high, draw.coefficient(), low, draw.coefficient())
    if chance < .9:
        return draw.filled("sqrt(%s) + sqrt(%s) + sqrt(%s) = {a}" % (draw.line(), draw.line(), draw.line()))
    return draw.filled("sqrt(%s)*sqrt(%s) = {c}" % (draw.inside(), draw.line()))


def _sizes(draw):
    """An absolute value with x outside it, or two."""
    if draw.draws.random() < .4:
        return "abs(%s) = %s" % (draw.inside(), draw.filled(draw.one(("{a}*x + {b}", "x", "{a}*x", "{b} - x"))))
    return draw.filled("abs(%s) %s abs(%s) = {c}" % (draw.line(), draw.one("+-"), draw.line()))


def rewritten(draw):
    """What a rewrite makes an equation of one piece."""
    chance = draw.draws.random()
    return (_logarithms if chance < .35 else _powers if chance < .6 else _roots if chance < .87 else _sizes)(draw)


def product(draw):
    chance = draw.draws.random()
    if chance < .5:
        other = draw.one((draw.piece(), draw.inside(), "x^2"))
        return draw.filled("(%s - {a})*(%s - {b}) = 0" % (draw.piece(), other))
    if chance < .75:
        return draw.filled("x*(%s) = {c}*x" % draw.piece())
    return draw.filled("(%s - {a})/(%s) = 0" % (draw.piece(), draw.one((draw.piece(), draw.line(), "x"))))


# Each kind, its share of a draw, and the chance of a name in a number's place.
KINDS = {
    "one piece": (55, 0, one_piece),
    "one in another": (55, 0, one_in_another),
    "by a rewrite": (75, 0, rewritten),
    "a product": (35, 0, product),
    "sin, cos, tan": (20, 0, waves),
    "one piece, names": (70, .45, lambda draw: one_piece(draw, (1, 1, 1, 2))),
    "by a rewrite, names": (55, .4, rewritten),
    "a product, names": (20, .4, product),
    "sin, cos, tan, names": (15, .45, waves),
}


def drawn(seed, count):
    """About `count` equations from a seed, no two alike, as pairs of a kind
    and an equation with the name it is solved for."""
    draws = random.Random(seed)
    shares = sum(share for share, _, _ in KINDS.values())
    for kind, (share, named, make) in KINDS.items():
        seen, wanted = set(), max(1, round(share * count / shares))
        while len(seen) < wanted:
            draw = Draw(draws, named)
            written = make(draw)
            # Any of the names is solved for at times, as a formula is.
            name = "x" if not draw.used or draws.random() < .8 else draws.choice(draw.used)
            asked = "%s ; %s" % (written, name)
            if named and not draw.used or asked in seen:
                continue
            equation, _ = text.question(asked)
            if has(equation, name):
                seen.add(asked)
                yield kind, "%s ; %s" % (text.equation(equation), name)
