"""Powers of one thing to fractions, as whole powers of a few of them.

To SymPy's polynomials e^(−0.693) is the 693rd power of e^(1/1000), and what is of the second degree in it takes them
half a minute. Here it is one symbol, and so is a power of 2 or 10 to a decimal, and one of e to a decimal times a
letter. What is true of the powers that are there together is kept where few symbols say it (`_steps`): e^(−1.386) is
the square of e^(−0.693), 10^0.699 is 10/10^0.301, and e^0.798 is e^0.693·e^0.105.

Where more would be needed a power is a symbol of its own beside the others. A polynomial in the symbols that is not 0
then shows nothing of the number, which is asked of the number itself: with the powers back in their places SymPy joins
those of one thing by itself, so that what is 0 by their rule alone is 0 as it stands.
"""

import sympy

from . import factors

# The highest power that is left to SymPy, and the largest root of a number, as 2^(1/12) between two notes.
MOST_TIMES, MOST_ROOT = 24, 12
# How many of others one is made of at most, and beside how many steps that is looked for.
MOST_OF_EACH, MOST_STEPS = 4, 12
# The largest that is_small lets by. Of 7,900 terms one was cancelled in 0.04 s and of 14,800 another was not in 3 s, and
# with eight symbols it took 1.5 s, with ten 11 s.
MOST_SYMBOLS, MOST_TERMS = 7, 10_000


def powers(part):
    """The powers whose product a power is, one for each term of what it is to: e^(2a + 1) is e^(2a) and e."""
    base, exponent = part.as_base_exp()
    return [(base, *term.as_coeff_Mul()) for term in sympy.Add.make_args(sympy.expand_mul(exponent))]


def factor_list(value):
    """sympy.factor_list of a value, with each such power one symbol as it is taken apart: one that something is divided by
    is a factor by itself where it has a letter in it, and is in the number where it has none."""
    shared = Shared([value])
    if not shared:
        return sympy.factor_list(value)
    value, below = sympy.expand(shared.put(value)), {}
    for term in sympy.Add.make_args(value):
        for symbol, count in term.as_powers_dict().items():
            if symbol in shared and count.is_Integer and count < below.get(symbol, 0):
                below[symbol] = count
    number, found = sympy.factor_list(sympy.expand(value * sympy.Mul(*(one ** -count for one, count in below.items()))))
    scales = [_least(shared.back(factor)) for factor, _ in found]
    found = [(sympy.expand(shared.back(factor) / scale), int(count)) for (factor, count), scale in zip(found, scales)]
    number = shared.back(number) * sympy.Mul(*(scale ** count for scale, (_, count) in zip(scales, found)))
    for symbol, count in below.items():
        power = shared.back(symbol)
        if power.free_symbols:
            found.append((1 / power, int(-count)))
        else:
            number *= power ** count
    return number, found


def at_its_least(whole):
    """A sum times the power of each number that leaves none larger than it has to be, which is 0 where the sum is."""
    return sympy.expand(whole / _least(whole)) if Shared([whole]) else whole


def _least(whole):
    """The power of each number that is in every term of a sum, at the least that any has: e^17 of a·e^18 − 2·e^17. Without
    it no power is larger than it has to be, whatever the sum was multiplied by."""
    raised = []
    for term in sympy.Add.make_args(whole):
        raised.append({})
        for part in filter(_is_power, sympy.Mul.make_args(term)):
            for base, times, rest in powers(part):
                if rest == 1 and times.is_Rational and base.is_number:
                    raised[-1][base] = raised[-1].get(base, 0) + times
    return sympy.Mul(*(base ** min(one.get(base, 0) for one in raised) for base in set().union(*raised)))


def is_small(value):
    """Whether what is a quotient of polynomials in such powers and letters is taken apart, or cancelled, in a moment: by how
    many of both there are, and how many terms polynomials of its degrees may have. What has no such power is."""
    shared = Shared([value])
    if not shared:
        return True
    for part in sympy.fraction(sympy.together(shared.put(value))):
        those, terms = sorted(part.free_symbols, key=str), 1
        for degree in sympy.Poly(part, *those).degree_list() if those else ():
            terms *= degree + 1
        if len(those) > MOST_SYMBOLS or terms > MOST_TERMS:
            return False
    return True


def by_symbols(way, value):
    """What a function of SymPy's makes of a value, with each such power one symbol as it does."""
    shared = Shared([value])
    return shared.back(way(shared.put(value)))


def _is_sum_or_product(value):
    return value.is_Add or value.is_Mul or value.is_Pow and value.exp.is_Integer and value.base is not sympy.E


def _is_power(value):
    return value.is_Pow or isinstance(value, sympy.exp) or value is sympy.E


def _is_of_a_number(base, rest):
    return rest == 1 and base.is_Rational and base > 0


class Shared:
    """The powers in some values that are written by others: `put` has a symbol for each, and `back` the powers again. It
    is false where there are none."""

    def __init__(self, values):
        found = {}
        for value in values:
            for base, times, rest in self._in(value):
                found.setdefault((base, rest), set()).add(times)
        numbers = [key for key in found if _is_of_a_number(*key)]
        # Each number raised as whole powers of some with no factor in common: 10^0.3 beside 2^0.3 is 2^0.3·5^0.3.
        self._of_numbers = factors.with_none_in_common(part for base, _ in numbers for part in factors.parts(base))
        for key in numbers:
            for count in found.pop(key):
                for one, times in factors.counts(key[0], self._of_numbers).items():
                    found.setdefault((sympy.Integer(one), sympy.S.One), set()).add(count * times)
        self._written, self._back = {}, {}
        for (base, rest), counts in sorted(found.items(), key=lambda each: str(each[0])):
            is_number = _is_of_a_number(base, rest)
            if is_number and all(count.q <= MOST_ROOT for count in counts):
                # Beside 2^0.15 it is with symbols that 2^(1/4) is written, and without one it is a root as any other.
                continue
            under = int(sympy.ilcm(1, 1, *(count.q for count in counts)))
            wholes = {int(count * under): count for count in counts}
            if not is_number and max(map(abs, wholes)) <= MOST_TIMES and len({count.q for count in counts}) == 1:
                # SymPy has one symbol for these. For e^(1/10), e^(1/5) and e^(1/2) it has three, and may not end.
                continue
            steps, written = _steps(wholes, under if is_number else 0)
            named = {}
            for step in steps:
                named[step] = sympy.Dummy("p%d" % len(self._back), positive=None if rest.free_symbols else True)
                self._back[named[step]] = sympy.Pow(base, rest * sympy.Rational(step, under))
            for count, (whole, of) in written.items():
                self._written[base, rest, wholes[count]] = sympy.Mul(
                    base ** whole if whole else 1, *(named[step] ** times for step, times in of.items()))

    def __bool__(self):
        return bool(self._back)

    def __contains__(self, symbol):
        return symbol in self._back

    @staticmethod
    def _in(value):
        """The powers in a value that may be more than SymPy is to have, each as what is raised, a fraction and what that
        is times: those that stand in sums, products and whole powers alone."""
        if _is_sum_or_product(value):
            for part in value.args:
                yield from Shared._in(part)
        elif _is_power(value):
            for base, times, rest in powers(value):
                if times.is_Rational and (not _is_of_a_number(base, rest) or times.q > 1):
                    yield base, times, rest

    def put(self, value):
        """A value with symbols for such powers."""
        if not self._back:
            return value
        if _is_sum_or_product(value):
            return value.func(*map(self.put, value.args))
        return sympy.Mul(*(self._put_one(*one) for one in powers(value))) if _is_power(value) else value

    def _put_one(self, base, times, rest):
        if times.is_Rational:
            if _is_of_a_number(base, rest):
                parts = [((sympy.Integer(one), sympy.S.One, times * many), one ** (times * many))
                         for one, many in factors.counts(base, self._of_numbers).items()]
                if any(key in self._written for key, _ in parts):
                    return sympy.Mul(*(self._written.get(key, power) for key, power in parts))
            if (base, rest, times) in self._written:
                return self._written[base, rest, times]
        return sympy.Pow(base, times * rest)

    def back(self, value):
        return value.xreplace(self._back) if self._back else value


def _steps(counts, one):
    """A few whole numbers, and each of `counts` as how many times `one`, where that is not 0, and each of those it is the
    sum of. `one` is what stands for the number that is raised, itself: 10^0.699 is 10·(10^0.301)⁻¹."""
    groups = []
    for count in sorted(counts, key=lambda count: (abs(count), count)):
        for group in groups:
            step = int(sympy.igcd(group[0], count))
            if max(map(abs, (count, *group[1]))) // step <= MOST_TIMES:
                group[0] = step
                group[1].append(count)
                break
        else:
            groups.append([abs(count), [count]])
    steps, told = [], {}
    for step, its in groups:
        made = _made_of(step, steps, one)
        if made is None:
            # a² − e^1.386 is (a − e^0.693)(a + e^0.693), beside another with three places.
            step = step // 2 if step % 2 == 0 and max(map(abs, its)) // step * 2 <= MOST_TIMES else step
            steps.append(step)
        whole, of = made or (0, {step: 1})
        for count in its:
            times = count // step
            told[count] = whole * times, {each: many * times for each, many in of.items()}
    return steps, told


def _made_of(step, steps, one):
    """A step as so many times `one` and a few times one or two others, or None."""
    if len(steps) > MOST_STEPS:
        return None
    each = [times for times in range(-MOST_OF_EACH, MOST_OF_EACH + 1) if times]
    for place, first in enumerate(steps):
        for times in each:
            left = step - times * first
            if left == 0 or one and left % one == 0:
                return left // one if one else 0, {first: times}
            for second in steps[:place]:
                for many in each:
                    rest = left - many * second
                    if rest == 0 or one and rest % one == 0:
                        return rest // one if one else 0, {first: times, second: many}
    return None
