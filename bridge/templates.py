"""Works out the templates a request holds, innermost first, before its
operation runs: a derivative, an integral, a sum, a product and a limit,
which build.py builds held back. Each is worked out, or the request says in
a sentence why it is not, so an integral, a sum, a product or a limit SymPy
could not do is never given as though it were an answer.

- An integral SymPy hands back undone says no-antiderivative. A line of
  numbers with a definite one in it is then its decimal (undone.py). An
  indefinite integral's antiderivative is differentiated and compared with
  the integrand (check.py), on both sides of 0 for each name, and that of
  a line that is real is given in a real form (real_form.py), where one is
  found. A definite
  integral is held to that integral worked out in numbers, on both sides of
  0 too for each other name in it (areas.py), and says check-failed where
  nothing found is it. One that is right for some values of its letters, as
  its antiderivative jumps between the ends for others (jumps.py), says for
  which, or is not given. One whose value is infinite or undefined, or only
  bounded, as for sin x from 0 to infinity or 1/(x − 1) from 0 to 2, says
  does-not-converge, as does one whose line has a pole between the ends
  whatever its letters are, or is too large far off (poles.py). One that
  has a pole for some values of them says for which it has none, and where
  that is not told is given only if it is held at every point tried. One
  of a quotient in sines and cosines with a letter in it is given with no
  jump in it (waves.py). Of an integral of an integral each is
  worked out by itself, the inner one first.
- A sum or a product whose value is infinite or undefined says
  does-not-converge, as does a sum SymPy leaves undone and finds does not
  converge, and one to ∞ whose terms are too large far off (poles.py); any other left undone says could-not-do-this.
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

SymPy works with one that is held back as with any name: 0 times it is 0,
and it less itself is 0, before it is worked out. So each integral, sum,
product and limit inside an expression is worked out first (`placed`),
before the expression is built for its operation. One that comes to a
number, ∞ and −∞ among them, stands in the expression as that number
typed, of which build.py makes what it makes of the number typed: 0 over
a limit that is 0 is not defined. One with no value gives the whole its
own sentence, and an infinity that is not real is no value: 0 times the
sum of i·n does not converge. One whose value has a name in it stays as
it is.

A limit, a sum, a product and an integral from one number to another are
built with SymPy's own powers (build.OWN) and worked out as they were: a
limit makes an odd root real on each side by a rule of its own (sides.py).
What one comes to is then read as the app reads it written (build.as_read),
for the line it stands in, which is built so: but in solve's equation,
whose powers are SymPy's own throughout. A derivative and an integral with
no ends are of the line as the app reads it, and an antiderivative of an odd
root is held to that (`antiderivative`).

Each is worked out once for a request, what it failed with as much as
what it came to (`Checks.worked`), and in the order SymPy works them out
in. Solve is the one exception, for a template that was not put as a
number, as one is whose value has a name in it. Solve holds its equation
as it was typed as well as built, and the two hold that template
differently (∫ 1·(2x) dx and ∫ 2x dx), so it is worked out for each. And a
solve asked again over the real numbers is given the expression as it was
placed, and what each template came to unless SymPy's state was put back
between: then both are worked out again, four workings in all, as
`solve |y| = 1 + ∫ 2x dx` has. The order is SymPy's so that a request
that stops at one it cannot do stops where it did before this was done,
having tried no other. Where one cannot be worked out, or is refused as it
is built with a value in it, nothing is written in for any, and the
request is answered as it was.
"""

import sympy

from . import areas, build, check, decide, jumps, pieces, poles, real_form, rows, sides, state, waves, write
from .build import TEMPLATES, OneSided
from .coding import Name, Refused
from .sentences import Failed

# The heads that have a value, each with the fewest children it has when
# it does, and the sentences that say one has none.
VALUED = {"integral": 4, "sum": 4, "product": 4, "limit": 3, "limit-left": 3, "limit-right": 3}
NO_VALUE = ("does-not-converge", "limit-does-not-exist", "not-defined", "not-finite")
# The largest number, either way, with which the templates it is put into
# are worked out with it in place (bridge/__init__.py): each is there to
# bound the time that takes. Where the name it is put for stands inside a
# sum, a product or an integral, MOST_SUMMED: the sum of nᵃ/2ⁿ with 3 for
# a takes 0.3 s to work out, with 6 0.5 s, with 10 13 s and with 14 98 s,
# and the integral of tᵃ·sin t from 0 to 1 with 6 takes 1.2 s and with 20
# is not done in 20 s. Where it stands in limits alone, MOST_PUT: of 8
# limits with a in a power or a product, each takes under 0.15 s with 20,
# −20 or 39/2 for a.
MOST_PUT = 20
MOST_SUMMED = 6
# What SymPy gives for a value that is infinite, undefined or only bounded.
_NO_VALUE = (sympy.S.Infinity, sympy.S.NegativeInfinity, sympy.zoo, sympy.nan)


def _no_value(value):
    """Whether what a template came to is no value: an infinity, what is
    undefined or only bounded, or a number with one of those in it, as
    SymPy gives ∞ + 1/c for the integral of e^(−cx) to ∞ once it knows
    that c is below 0, and then simplifies that to 0."""
    return value in _NO_VALUE or value.has(sympy.AccumBounds) \
        or bool(value.is_number) and value.has(*_NO_VALUE)


def _is_beside_infinity(value):
    """Whether there is an ∞, or what is undefined, among the terms of what a template came to: it is then no value, and it
    does not say that there is none. One in pieces is not given with one (pieces.where)."""
    return value.replace(sympy.Piecewise, lambda *_: sympy.S.One).has(*_NO_VALUE)


def antiderivative(integrand, variable, checks, over=None):
    """An antiderivative of `integrand`, once its derivative is found to be that (check.py), on both sides
    of 0 for each name. Where SymPy's is not, as one it finds for a variable above 0 may not be, that of the
    line in terms of its one root is tried (`_by_its_root`), and held to the same. SymPy has no
    rule for an odd root as the app reads one (rows.OddRoot). So it is asked with each as its own power,
    which each is where what is under it is above 0, and what it finds is read as the app reads it written:
    that is given once its derivative, so read, is the integrand as it is read, which holds wherever what
    is under a root is, above 0 or below it. Where it is not, as SymPy joined an odd root with an even one
    on the way, each term is asked by itself (`_of_a_term`), and the sum of those is given only where its
    derivative is shown to be the integrand exactly (`_over`), at no points: what failed of the whole at a
    point is not passed at others."""
    found = sympy.integrate(build.as_powers(integrand), variable)
    if not integrand.has(rows.OddRoot):
        return _real_or_as_found(found, integrand, variable, checks, over)
    try:
        return checks.antiderivative(build.as_read(found), integrand, variable, _over)
    except Failed as failed:
        terms = sympy.Add.make_args(integrand)
        if failed.key != "check-failed":
            raise
        found = sympy.Add(*(_of_a_term(term, variable, found if len(terms) == 1 else None) for term in terms))
        if found.has(sympy.Integral) or _over(sympy.diff(found, variable) - integrand) != 0:
            raise failed from None
        checks.passed.append("symbolically")
        return found


def _real_or_as_found(found, integrand, variable, checks, over=None):
    """An antiderivative SymPy found once it is held, or, where it is not, that of the line in terms of its one root,
    where that is real; or else one in a real form (real_form.py), held to the line as any is; or else as it was, or
    what it failed with. One in pieces of which none is for all but single values has no writing (pieces.py), so what
    else there may be is tried before it: to simplify the slope of that of √(a − x²) took SymPy two minutes. So is it
    where what SymPy found is not real, and is the line's at points: to simplify the slope of that may take as long."""
    is_in_stretches, given = found.has(sympy.Piecewise) and pieces.main(found) is None, None
    is_tried = not is_in_stretches and _is_held_and_not_real(found, integrand, variable, checks)
    if is_tried:
        real = _in_a_real_form(found, integrand, variable, checks)
        if real is not None:
            return real
    before = len(checks.passed)
    try:
        if not is_in_stretches:
            given = checks.antiderivative(found, integrand, variable, over)
    except Failed as failed:
        if failed.key != "check-failed":
            raise
    if given is None:
        by_its_root = _by_its_root(integrand, variable)
        try:
            given = by_its_root and checks.antiderivative(by_its_root, integrand, variable, over)
        except Failed:
            pass
    if given is not None and (is_tried and given == found or real_form.is_real(given, integrand, variable)):
        return given
    passed = checks.passed[before:]
    del checks.passed[before:]
    # Of a line whose answer is not held, a real one is held as any answer is: SymPy may be wrong of both by a little.
    real = _in_a_real_form(found if given is None else given, integrand, variable, checks,
                           over if given is None else _over_its_roots)
    if real is not None:
        return real
    if given is None and is_in_stretches:
        return checks.antiderivative(found, integrand, variable, over)
    if given is None:
        raise Failed("check-failed")
    checks.passed += passed
    return given


def _is_held_and_not_real(found, integrand, variable, checks):
    """Whether what SymPy found is not real and has the line for its slope at points, with nothing worked out of the
    difference between the two and nothing recorded."""
    if found.has(sympy.Integral) or real_form.is_real(found, integrand, variable):
        return False
    try:
        check.Checks(checks.points).antiderivative(found, integrand, variable, lambda difference: difference)
    except Failed:
        return False
    except Exception:  # noqa: BLE001 - it is then held as any is, with what SymPy fails at here left out
        state.restore()
        return False
    return True


def _over_its_roots(difference):
    """What is over a difference once it is one quotient, multiplied out, with the square of each cosine in it as that
    of a sine: it is 0 where that shows the difference to be. What SymPy may be asked to simplify it for has no bound:
    of the slope of what it finds for 1/((x² + a² + b²)(x² + b²)), with √(−1/(a² + b²)) in it, it took minutes."""
    over = sympy.expand(sympy.expand(sympy.fraction(sympy.together(difference.rewrite(sympy.tan, sympy.cos)))[0]))
    return sympy.expand(over.replace(
        lambda part: part.is_Pow and isinstance(part.base, sympy.cos) and part.exp.is_Integer and part.exp > 1,
        lambda part: (1 - sympy.sin(*part.base.args) ** 2) ** (part.exp // 2) * part.base ** (part.exp % 2)))


def _in_a_real_form(found, integrand, variable, checks, over=_over_its_roots):
    """The first real form there may be of an antiderivative that is held to the line, or None. SymPy is asked to
    simplify nothing as it is held with `_over_its_roots`, as is done where there is an answer that is held already,
    which is not to be lost to a long search."""
    try:
        for other in _real_forms(found, integrand, variable):
            if _is_writable(other) and real_form.is_real_with(other, integrand, variable):
                try:
                    return checks.antiderivative(other, integrand, variable, over)
                except Failed:
                    continue
    except Exception:  # noqa: BLE001 - what SymPy fails at with names that are real leaves what it found with any
        state.restore()
    return None


def _is_writable(value):
    """Whether an expression, or the piece of one in pieces that is given, has a writing, as one with a power of a
    number whose turns about 0 SymPy counts has not, and is not too long to hold to its line."""
    whole = pieces.main(value)
    value = whole[0] if whole else value
    if any(count > areas.LONGEST for count, _ in enumerate(sympy.preorder_traversal(value))):
        return False
    try:
        write.write(value, True)
    except Failed:
        return False
    return True


def _real_forms(found, integrand, variable):
    """What may be a real antiderivative (real_form.forms), and that in terms of the line's one root, where the names
    and the root are real."""
    yield from real_form.forms(found, integrand, variable)
    real = real_form.real_names(integrand, variable)
    found = _by_its_root(integrand.xreplace(real), real[variable], True)
    if found is not None:
        yield found.xreplace({number: name for name, number in real.items()})


def _by_its_root(integrand, variable, is_real=False):
    """What may be an antiderivative of a line whose every root with the variable in it is of one c·xᵏ + d.
    Its terms with no such root are SymPy's to do. In the others, with t for the root, x^(k − 1) dx is
    n·t^(n − 1) dt/(c·k), and where what is left has x in xᵏ alone they are a quotient of polynomials in t,
    whose antiderivative is made of whole powers of t and of logarithms, with no root SymPy made of another:
    its slope is the line on both sides of 0. None where the line is no such one, or SymPy does not do it."""
    roots = [power for power in integrand.atoms(sympy.Pow) if power.has(variable) and not power.exp.is_Integer]
    under = roots[0].base if roots else variable
    if not roots or not under.is_polynomial(variable) \
            or any(root.base != under or not root.exp.is_Rational for root in roots):
        return None
    polynomial = sympy.Poly(under, variable)
    count, number, rest = polynomial.degree(), polynomial.LC(), polynomial.nth(0)
    if len(polynomial.terms()) > 1 + (rest != 0):
        return None
    index = sympy.ilcm(1, *(root.exp.q for root in roots))
    # What x to the power k is, above 0 while its root is taken, so that x² is what it is a power of.
    whole, root = sympy.Dummy(positive=True), sympy.Dummy(real=True) if is_real else sympy.Dummy()
    line, plain = sympy.S.Zero, sympy.S.Zero
    for term in sympy.Add.make_args(integrand):
        line, plain = (line + term, plain) if term.has(*roots) else (line, plain + term)
    line = line.xreplace({power: root ** (power.exp * index) for power in roots}) * variable ** (1 - count)
    line = line.subs(variable, whole ** sympy.Rational(1, count)).subs(whole, (root ** index - rest) / number)
    if not line.is_rational_function(root):
        return None
    found = (real_form.of_quotient if is_real else sympy.integrate)(
        sympy.cancel(line * index * root ** (index - 1) / (count * number)), root)
    if found is None:
        return None
    found = found.subs(root, under ** sympy.Rational(1, index)) + sympy.integrate(plain, variable)
    return None if found.has(sympy.Integral, sympy.RootSum) else found


def _of_a_term(term, variable, found=None):
    """What may be an antiderivative of one term with an odd root in it. Where SymPy's antiderivative of the
    term with each odd root as its own power, `found` where it is known, is the term times a quotient of
    polynomials in the variable, as (2x/3)·√x is of ∛x·⁶√x, it is that quotient times the term as it is
    read: the two are one where the variable is above 0, and what is given is held to the line by its
    derivative."""
    powers = build.as_powers(term)
    found = sympy.integrate(powers, variable) if found is None else found
    if found.has(sympy.Integral):
        return found
    times = sympy.simplify(found / powers)
    return times * term if times.is_rational_function(variable) else build.as_read(found)


def _over(difference):
    """What is over a difference once it is one quotient, multiplied out, with each power of an odd root in
    it under the root's index (rows.reduced): it is 0 where the difference is. SymPy, to which an odd root
    is a function it knows nothing of, does not see in a sum that (∛x)⁴ is x·∛x."""
    over = sympy.fraction(sympy.together(build.joined(difference)))[0]
    return sympy.expand(rows.reduced(sympy.expand(over)))


class _Keeping(sympy.Integral):
    """An integral that keeps the antiderivative SymPy finds of its line as it is worked out from one number to another,
    which it says nothing of, with the name it is in."""
    kept = []

    def _eval_integral(self, f, x, **hints):
        found = super()._eval_integral(f, x, **hints)
        # What it asks of parts of a line comes before what it has of the whole.
        self.kept[:] = [(found, x)]
        return found


class _Whole:
    """An integral from one number to another, and the antiderivative that SymPy has it by."""

    def __init__(self, template):
        self.template, self._kept, self._found, self.is_never_real = template, None, None, False
        (self.variable, *_), = template.limits

    def doit(self):
        """What SymPy gives for the integral, with the antiderivative it has it by kept."""
        _Keeping.kept.clear()
        found = _Keeping(self.template.function, *self.template.limits).doit()
        if _Keeping.kept:
            (kept, name), = _Keeping.kept
            self._kept = None if kept is None else kept.xreplace({name: self.variable})
        return found.replace(_Keeping, sympy.Integral) if found.has(_Keeping) else found

    def found(self):
        """SymPy's antiderivative as the app reads it, with its logarithms of what is one but for a number as one, and as
        it was, in a list; or none."""
        if self._found is None:
            found = _of_sympy(self.template.function, self.variable) if self._kept is None else \
                None if self._kept.has(sympy.Integral, *_NO_VALUE) else build.as_read(self._kept)
            self._found = [] if found is None else \
                list(dict.fromkeys([jumps.with_one_logarithm(found, self.template.function, self.variable), found]))
        return self._found


def _of_sympy(line, variable):
    """SymPy's antiderivative of a line, as the app reads it; or None."""
    try:
        found = sympy.Integral(build.as_powers(line), variable).doit()
    except Exception:  # noqa: BLE001 - what SymPy fails at here leaves nothing told
        state.restore()
        return None
    return None if found.has(sympy.Integral, *_NO_VALUE) else build.as_read(found)


def _integral(template, checks):
    if len(template.limits[0]) == 1:
        return antiderivative(template.function, template.limits[0][0], checks)
    checks.asks, without_jumps, grows = _of_waves(template) or (_asked(template), None, False)
    if grows:
        # Any that SymPy finds has a tangent in it, and jumps.
        found = _held_or_failed(without_jumps, template, checks)
    else:
        try:
            found = _by_sympy(template, checks)
            if found.has(sympy.floor):
                raise Failed("could-not-do-this")
        except Exception as error:  # noqa: BLE001 - of a line in waves there may be another
            if without_jumps is None or not template.free_symbols:
                raise
            if not isinstance(error, Failed):
                state.restore()
            found = _held_or_failed(without_jumps, template, checks)
    left = pieces.left_to_ask(checks.asks or (), checks.runs)
    if left is None or left and any(isinstance(one, str) for one in pieces.said(left)):
        # That it holds for some values of a letter, and not for which, is no answer.
        raise Failed("check-failed")
    checks.asked += left
    return found


def _by_sympy(template, checks):
    """What an integral from one number to another comes to as SymPy finds it, once it is held (`_held`)."""
    found = checks.whole_of(template, _Whole).doit()
    if found.has(sympy.Integral) and not template.free_symbols:
        raise Failed("no-antiderivative")
    if _no_value(found):
        raise Failed("does-not-converge")
    found = _held(found, template, checks)
    if _is_beside_infinity(found):
        raise Failed("check-failed")
    return found


def _of_waves(template):
    """Of an integral of a quotient of polynomials in a sine and a cosine from one number to another (waves.py): what is
    asked of the letters in it for the line to have no pole between the ends, or None where that is not told; what it
    comes to by an antiderivative with no jump, where it has a letter in it; and whether that grows with the variable, as
    any with no jump then does. None of any other, and of a sum of waves. Failed where the line has a pole between the
    ends, whatever the letters are."""
    (variable, low, high), = template.limits
    waved = waves.read(template.function, variable) if template.function.has(*waves.WAVES) \
        and not any(end.is_infinite for end in (low, high)) else None
    if waved is None or not waved.is_divided() and waved.is_smooth():
        return None
    try:
        asks = waved.asks(low, high)
    except waves.Diverges:
        raise Failed("does-not-converge") from None
    found, grows = template.free_symbols and waved.between(low, high) or (None, False)
    return asks, found, grows and asks is not None


def _asked(template):
    """What an integral from one number to another asks of the letters in it for the line to have no pole between the ends
    (poles.py), or None where that is not told. Failed where it has one, or is too large far off, whatever they are."""
    (variable, low, high), = template.limits
    try:
        return poles.asks(template.function, variable, low, high)
    except poles.Diverges:
        raise Failed("does-not-converge") from None


def _held_or_failed(found, template, checks):
    """What an integral comes to by an antiderivative that has the line for its slope, once it is that in numbers at the
    points tried."""
    borne = areas.bears_out(found, template, checks.ranges, checks.asks)
    if borne == areas.WRONG:
        raise Failed("check-failed")
    return _recorded(found, borne, template, checks)


def _held(found, template, checks):
    """`found`, what SymPy gives for an integral from one number to another, where it is that integral worked out
    in numbers (areas.py), for each side of 0 the names in it can be on, and where that is not told; or, where it
    is not, what may be (`_others`), one that is held in the same way before one that is not told at some point; or
    Failed. That it was checked is recorded where a name in it stands free: one that an outer template runs over is
    no name in the answer, and nothing holds what that template comes to. That it was not is recorded wherever it
    stands, as the whole is checked no further than each part of it. Of one with no name neither is: it is held to
    the one integral it is of, so as not to be given where that is another number, and says as it did that it was
    not checked, as no exact working shows it. One with a name that SymPy hands back undone, as it does that of
    √(a² − x²), whose names it takes for any numbers, is what else may be that is held at every point, or
    no-antiderivative, as one whose line has a function of the variable in it is at once."""
    if found.has(sympy.Integral):
        if not template.function.is_algebraic_expr(template.limits[0][0]):
            raise Failed("no-antiderivative")
        borne, found = _written_real(found, areas.HELD, template, checks)
        if found.has(sympy.Integral):
            raise Failed("no-antiderivative")
        return _recorded(found, borne, template, checks)
    if not areas.is_written(found, True) and not found.has(sympy.Piecewise):
        if template.free_symbols:
            try:
                others = (other for ways in (_others, _real_others) for other in ways(found, template, checks))
                borne, other = _mended(others, template, checks)
                if borne == areas.HELD:
                    return _recorded(other, borne, template, checks)
            except Failed:
                pass
        # What it is simplified to may have a writing, and is what is given and held then.
        found = sympy.simplify(found)
        if template.free_symbols and not areas.is_written(found, True):
            raise Failed("check-failed")
    whole = pieces.main(found)
    given = whole[0] if whole else found
    # One that has no writing is no answer, and can be long to simplify.
    is_written_real = whole is None or template.has(sympy.I) or not real_form.is_of_no_real_number(given) \
        or not (given.has(sympy.RootSum) or _is_writable(given)) \
        or not real_form.is_of_no_real_number(sympy.simplify(given))
    if is_written_real and areas.is_so_for_all(given, template):
        return found
    borne = _borne(found, template, checks)
    if borne == areas.WRONG:
        borne, found = _mended_or_where(found, template, checks)
    elif not is_written_real:
        borne, found = _written_real(found, borne, template, checks)
    return _recorded(found, borne, template, checks)


def _recorded(found, borne, template, checks):
    """`found`, once how it was checked is recorded, as `_held` says. Where the line may have a pole between the ends that
    is not told of, one that is not held at every point tried is not given."""
    if checks.asks is None and borne != areas.HELD:
        raise Failed("check-failed")
    is_in_pieces = found.has(sympy.Piecewise)
    if is_in_pieces and not (borne == areas.HELD and areas.is_without_poles(template)):
        checks.is_told_in_pieces = False
    if not template.free_symbols:
        return found
    if borne != areas.HELD:
        checks.passed.append("no")
    elif not template.free_symbols <= checks.ranges.keys():
        checks.passed.append(check.OF_A_PIECE if is_in_pieces else "numerically")
    return found


def _borne(found, template, checks):
    """What areas.bears_out says of `found`, or, where it is in pieces, of the piece that is given."""
    whole = pieces.main(found)
    return areas.bears_out(whole[0] if whole else found, template, checks.ranges, checks.asks, checks.whole_of(template, _Whole))


def _mended(others, template, checks):
    """The first of `others` that is held, or the first that is but for where nothing is told, and which it is. One
    with an integral left undone in it, which would be held to itself, or with no value is passed over."""
    partly, tried = None, set()
    for other in others:
        if other.has(sympy.Integral) or other in tried or _no_value(other):
            continue
        tried.add(other)
        borne = _borne(other, template, checks)
        if borne == areas.HELD:
            return borne, other
        if borne == areas.PARTLY and partly is None:
            partly = other
    if partly is None:
        raise Failed("check-failed")
    return areas.PARTLY, partly


def _mended_or_where(found, template, checks):
    """What `_mended` gives of what else may be the integral, where that is held; or `found` with what is asked of the
    letters for it to be that: that what an antiderivative may have a break where it is 0 is on one side of 0 from the
    one end to the other. What is asked is asked of as few of those as it takes for it to be held."""
    failed, partly = None, None
    try:
        partly = _mended(_others(found, template, checks), template, checks)
        if partly[0] == areas.HELD:
            return partly
    except Failed as one:
        failed = one
    if template.free_symbols and checks.asks is not None:
        (variable, low, high), before = *template.limits, checks.asks
        for under in jumps.breaks(sympy.Tuple(template.function, *checks.whole_of(template, _Whole).found()), variable):
            asked = poles.asks_not_0(under, variable, low, high)
            if asked and under.has(variable):
                checks.asks = decide.both(before, asked)
                if checks.asks is not None and _borne(found, template, checks) == areas.HELD:
                    return areas.HELD, found
        checks.asks = before
    if partly is None:
        raise failed
    return partly


def _written_real(found, borne, template, checks):
    """What an integral of a line that is real comes to written with no ⅈ, and what areas.bears_out says of that, no
    less than it says of `found`, which SymPy wrote with ⅈ, as it does that of 1/(x² + a²) from 0 to 1; or `found`."""
    others = (other for other in _real_others(found, template, checks)
              if not (other.has(*areas.INFINITIES) or real_form.is_of_no_real_number(other)))
    try:
        told, other = _mended(others, template, checks)
    except Exception as error:  # noqa: BLE001 - what SymPy fails at here leaves what it found
        if not isinstance(error, Failed):
            state.restore()
        return borne, found
    return (told, other) if told == areas.HELD or borne != areas.HELD else (borne, found)


def _real_others(found, template, checks):
    """What else such an integral may be. What an antiderivative with names in it comes to at ∞ is not told, as
    tan⁻¹(∞/a) is not, and none is looked for there. Of a line with no root of the variable a real form alone is tried
    first, for which SymPy is not asked for that of any names: it has just found the integral by it, and takes as long
    again. That of a quotient of polynomials is looked for in no other way. Of a line that is never real there is none."""
    if checks.whole_of(template, _Whole).is_never_real:
        return
    variable, line = template.limits[0][0], template.function
    is_quotient = line.is_rational_function(variable)
    ways = (True,) if is_quotient else (False,) if line.is_algebraic_expr(variable) else (True, False)
    if not template.free_symbols or not template.has(*areas.INFINITIES):
        for is_real in ways:
            between = _between(template, checks, is_real)
            if between is not None:
                yield between
    yield from _by_terms(found, template)


def _between(template, checks, is_real=False):
    """What an antiderivative held to the line on both sides comes to between the ends, or None, as where an end is ∞
    and what it comes to there is not told, as tan⁻¹(∞/a) is not: one in a real form alone with `is_real`, and any otherwise."""
    (variable, low, high), = template.limits
    line, held = template.function, check.Checks(checks.points)
    try:
        whole = _in_a_real_form(sympy.Integral(line, variable), line, variable, held) if is_real \
            else antiderivative(line, variable, held, _over_its_roots)
    except Failed:
        return None
    if whole is None:
        return None
    return _from_end_to_end(whole, template)


def _others(found, template, checks):
    """What an integral from one number to another may be where `found`, what SymPy gives for names above 0, is
    not it on the other side: what it may be by itself or by its terms, and what an antiderivative held to the line
    on both sides comes to between the ends."""
    yield from _by_terms(found, template)
    for whole in checks.whole_of(template, _Whole).found():
        whole = _from_end_to_end(whole, template)
        if whole is not None:
            yield whole
    found = _between(template, checks)
    if found is not None:
        yield found


def _from_end_to_end(whole, template):
    """What an antiderivative comes to at the one end of an integral less what it comes to at the other, or what it goes to
    beside an end that is a number and where it has no value, as (x − a)·ln(a − x) has none at a; or None."""
    (variable, *ends), = template.limits
    if whole.has(sympy.meijerg, sympy.hyper):
        return None
    try:
        values = [whole.subs(variable, end) for end in ends]
        for place, (end, side) in enumerate(zip(ends, "+-")):
            if values[place].has(*_NO_VALUE):
                if end in areas.INFINITIES:
                    return None
                values[place] = sympy.limit(whole, variable, end, side)
    except Exception:  # noqa: BLE001 - what SymPy fails at here is no answer
        state.restore()
        return None
    return None if any(value.has(sympy.Limit, *_NO_VALUE) for value in values) else values[1] - values[0]


def _by_terms(found, template):
    """The real part of `found`, as a line that is real has a real integral, with each logarithm of the size of what
    it is of; and the sum of what SymPy finds for each term with the size of each name of which the term is the same
    with minus the name, as √(x² + a²) is."""
    if found.has(sympy.log) and not found.has(sympy.Integral):
        yield found.replace(sympy.log, lambda under: sympy.log(abs(under))).subs(sympy.I, 0)
    variable, line = template.limits[0][0], template.function
    terms = sympy.Add.make_args(sympy.expand_mul(line))
    if (found.has(sympy.Integral) or real_form.is_of_no_real_number(found)) and line.is_rational_function(variable):
        # SymPy looks for the real roots of what one is divided by for minutes, where it is of the fourth degree.
        terms = real_form.in_parts(line, variable) or ()
    found = sympy.S.Zero
    for term in terms:
        sizes = {name: sympy.Dummy(positive=True) for name in sorted(term.free_symbols - {variable}, key=str)
                 if term.subs(name, -name) == term}
        found += real_form.of_names(sympy.Integral(term.xreplace(sizes), *template.limits).doit(), sizes)
    if terms:
        yield found


def _sum_or_product(template):
    (name, _, end), *others = template.limits
    if isinstance(template, sympy.Sum) and end is sympy.oo and not others and poles.is_too_large(template.function, name):
        raise Failed("does-not-converge")
    found = template.doit()
    if found.has(sympy.Sum, sympy.Product):
        if isinstance(template, sympy.Sum) and _is_divergent(template):
            raise Failed("does-not-converge")
        raise Failed("could-not-do-this")
    if _no_value(found):
        raise Failed("does-not-converge")
    if _is_beside_infinity(found):
        raise Failed("check-failed")
    return found


class Untold(NotImplementedError):
    """SymPy cannot tell whether a sum converges. It says so as it is
    asked, with nothing half done, so its state need not be put back for
    it; the request it ends says what it said before."""


def _is_divergent(series):
    """Whether SymPy finds that a sum does not converge. Of one with a
    name beside its variable, as the sum of xⁿ, it cannot tell."""
    try:
        return series.is_convergent() is sympy.S.false
    except NotImplementedError as error:
        raise Untold(*error.args) from None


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


class _Raised:
    """What working a template out raised, kept to be raised again."""

    def __init__(self, error):
        self.error = error


class _Left(Exception):
    """A template inside an expression could not be worked out."""


def _work(template, checks, root):
    """What a template comes to, worked out once for each request: what it
    failed with is kept as what it came to is, and raised again. What a
    limit, a sum, a product or an integral from one number to another came
    to with SymPy's own powers (build.OWN) is read as the app reads it
    written, its odd roots as `root` makes one, but where that is None.

    SymPy makes an integral of an integral into one, with the limits of
    each, the inner one's first. They are worked out one at a time, so
    that each antiderivative is held to its own integrand; inside one from
    one number to another each is, as the whole is there, with SymPy's own
    powers. Asked for two over one name at once, SymPy does not come to an
    end where the ends differ, as of x from 0 to −3 and then from 0 to 2."""
    if isinstance(template, sympy.Integral) and len(template.limits) > 1:
        *inner, last = template.limits
        within = _work(template.func(template.function, *inner), checks, root if len(last) == 1 else None)
        return _work(template.func(within, last), checks, root)
    if template not in checks.worked:
        before = len(checks.passed)
        try:
            checks.worked[template] = _worked(template, checks)
        except Exception as error:  # noqa: BLE001 - kept, and raised as it was
            checks.worked[template] = _Raised(error)
            raise
        finally:
            checks.of_templates.extend(checks.passed[before:])
    found = checks.worked[template]
    if isinstance(found, _Raised):
        raise found.error
    is_own = isinstance(template, (sympy.Limit, sympy.Sum, sympy.Product)) \
        or isinstance(template, sympy.Integral) and len(template.limits[0]) == 3
    return build.as_read(found, root) if is_own and root is not None and isinstance(found, sympy.Basic) else found


def _worked(template, checks):
    if isinstance(template, sympy.Integral):
        return _integral(template, checks)
    if isinstance(template, (sympy.Sum, sympy.Product)):
        return _sum_or_product(template)
    if isinstance(template, sympy.Limit):
        return _limit(template)
    return template.doit()


def placed(structure, checks, held=False, root=rows.odd_root):
    """`structure` with each integral, sum, product and limit inside it
    that comes to a number written as that number, typed, so that what is
    made of it is what is made of the number typed (build.py): 0 times one
    that is ∞ is not defined, and 1 over it is 0. Failed, with its own
    sentence, where one inside it has no value, whatever would be made of
    that: SymPy, given the sum of 1/n less itself, has 0 before either is
    worked out. One that is the whole of what is asked is left as it is.

    The expression is first settled as its operation will settle it, in
    SymPy's own order: where that fails, the operation fails the same way
    from what is kept, and nothing is tried that was not tried before
    this was done. `structure` is given back as it is where a template
    in it cannot be worked out, is refused as it is built with a value
    written in, or has SymPy fail at it: the operation then answers as
    it did. For the last, SymPy's state is put back first, as it may be
    left half done, and what was built is then built a second time. What
    SymPy fails at as the expression itself is built ends the request, as
    it did. Where `held`, as for Approximate, a power that would take long
    to make is held beside a template as it is anywhere else (sizes.py);
    one inside a template is too large, as it is without this."""
    if not holds(structure):
        return structure
    try:
        settle(build.build(structure, held, root), checks, root)
        without = []
        written = _written_in(structure, checks, without, root)
    except Failed as failed:
        if failed.key in NO_VALUE:
            raise
        return structure
    except (_Left, Untold):
        return structure
    except Exception as error:  # noqa: BLE001 - one SymPy fails at says so when its turn comes
        if not any(isinstance(found, _Raised) and found.error is error for found in checks.worked.values()):
            # Not of a template's working: the request ends with it here,
            # as it would as its operation built the same.
            raise
        # SymPy raised partway through a template, and may have left its
        # state half done.
        state.restore()
        return structure
    if without:
        raise without[0]
    return written


def is_small(replacement, name, structure):
    """Whether what `replacement` is built into is not a number too far
    from 0 to be put for `name` in the templates of `structure` and
    worked out there: past MOST_SUMMED either way where the name stands
    inside a sum, a product or an integral, and past MOST_PUT where it
    stands in limits alone. ∞ is not such a number, nor is what has a
    name in it, an integral, a sum, a product or a limit among them."""
    value = build.build(replacement)
    if not (isinstance(value, sympy.Expr) and value.is_number and value.is_finite):
        return True
    return abs(value) <= (MOST_SUMMED if _is_summed(name, structure) else MOST_PUT)


def _is_summed(name, structure, inside=False):
    """Whether `name` stands inside a sum, a product or an integral of a
    structure."""
    if isinstance(structure, Name):
        return inside and structure == name
    if isinstance(structure, int) or structure[0] in ("constant", "decimal"):
        return False
    inside = inside or structure[0] in ("sum", "product", "integral")
    rows = structure[1:] if structure[0] == "matrix" else [structure[1:]]
    return any(_is_summed(name, child, inside) for row in rows for child in row)


def holds(structure, heads=VALUED):
    """Whether a structure has in it an integral, a sum, a product or a
    limit that has a value, or one of `heads`."""
    if isinstance(structure, (int, Name)) or structure[0] in ("constant", "decimal"):
        return False
    rows = structure[1:] if structure[0] == "matrix" else [structure[1:]]
    return structure[0] in heads or any(holds(child, heads) for row in rows for child in row)


def _written_in(structure, checks, without, root):
    """`structure` with each template inside it written as what it comes
    to. One with no value is left, and what says so is put in `without`:
    it is the request's sentence only if every other can be worked out,
    whichever was typed first. _Left where one cannot be.

    The templates are found first, innermost first, and each is then
    worked out in turn from here, not from as deep as it stands in the
    structure: SymPy's own working of one goes deep enough."""
    whole = [_copied(structure)]
    for holder, place in _inside(whole, 0, True):
        made = holder[place]
        try:
            holder[place] = _typed(settle(build.build(made, root=root), checks, root), made)
        except Failed as failed:
            if failed.key not in NO_VALUE:
                raise _Left from None
            without.append(failed)
        except (Untold, Refused):
            raise _Left from None
    return whole[0]


def _copied(structure):
    """A structure whose lists are its own, to be written into."""
    if isinstance(structure, (int, Name)) or structure[0] in ("constant", "decimal"):
        return structure
    if structure[0] == "matrix":
        return [structure[0]] + [[_copied(entry) for entry in row] for row in structure[1:]]
    return [structure[0]] + [_copied(child) for child in structure[1:]]


def _inside(holder, place, whole=False):
    """Where each template that has a value stands in the structure at
    `place` of `holder`, innermost first, as the list that holds it and
    its place there; but for the structure itself where it is the
    `whole` of what is asked."""
    structure = holder[place]
    if isinstance(structure, (int, Name)) or structure[0] in ("constant", "decimal"):
        return []
    rows = structure[1:] if structure[0] == "matrix" else [structure]
    found = [where for row in rows for index in range(1 if row is structure else 0, len(row))
             for where in _inside(row, index)]
    if not whole and structure[0] in VALUED and len(structure) > VALUED[structure[0]]:
        found.append((holder, place))
    return found


def _typed(found, made):
    """What a template that came to `found` is written as: ∞ or −∞ typed,
    a finite number as it is written, where building what is written
    gives that number again, and otherwise the template `made`, as one is
    that has a name in its value, or a decimal SymPy worked out."""
    if found is sympy.oo:
        return ["constant", "infinity"]
    if found is -sympy.oo:
        return ["mul", -1, ["constant", "infinity"]]
    if not isinstance(found, sympy.Expr) or found.free_symbols or found.has(sympy.Float) or not found.is_finite:
        return made
    try:
        written = write.write(found)
        return written if build.build(written) == found else made
    except (Failed, Refused):
        return made


def settle(value, checks, root=rows.odd_root):
    """`value` with each template in it worked out, innermost first, each
    antiderivative checked and recorded in `checks`; or Failed with the key
    of the sentence that says why one is not. `root` is how the line was
    built (build.power): None where each power in `value` is SymPy's own,
    as solve's equation is built. An odd root of what held a template is
    made again of what that came to, of which nothing was asked before."""
    if not isinstance(value, sympy.Basic) or not value.has(*TEMPLATES):
        return value
    checks.ranges, checks.runs = areas.ranges_in(value), areas.runs_in(value)
    worked = value.replace(lambda part: isinstance(part, TEMPLATES), lambda part: _work(part, checks, root))
    return worked.replace(rows.OddRoot, root, simultaneous=False) if root and worked.has(rows.OddRoot) else worked
