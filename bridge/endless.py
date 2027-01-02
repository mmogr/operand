"""Polynomial equations in several unknowns that have no end of solutions, as families: some unknowns are any number, and
each other is a quotient of polynomials in those.

That there is no end of them has been shown (ideals.py). They are found by three rules, and by none for a shape:

- a product is 0 where a factor is, so the solutions are those of each factor put in its place;
- of A·u + B = 0, u is −B/A where A is not 0, and where A is 0 so is B. Both are gone on with, and nothing is divided by
  that is not shown not to be 0 or taken not to be;
- what nothing fixes is any number. Where the unknowns that are left in equations have an end of values, those are the
  roots of one polynomial, as they are in ideals.py.

The factors may have the root of one number in them: 4A(A·u² + B·u + C) is (2A·u + B)² − c·s² where B² − 4AC is a
number c times a square, and is 2A·u + B − r·s times the same with −r, where r² is c. So x² + y² = 0 is x = ±i·y. There is
one such r in a family, and that number, or a quarter of it where it is 4 times one, has no more than MOST_BITS binary
digits. What the rules do not finish is not given, nor any part of it (`Unfinished`): most often that is one curve that
does not factor, as x² + y² = 4 is.

Each step splits the solutions into parts that are together the same, and the factors are multiplied out again. The
equations are looked at each time as `ideals.basis` puts them together, so what they say together is seen.

- What a family asks is that nothing it divides by is 0, nor anything typed to be divided by. That an A was taken not to be
  0 on the way is not asked: a quotient that solves an equation wherever A is not 0 solves it wherever it has a value.
- Each family is put into the equations, with its free unknowns as they are (`_holds`).
- A quotient is in lowest terms, with the root of a number in it too.
- One that lies in another is left out (`_lies_in`).
- A family with i in it may have real solutions, as (0, 0) of x² + y² = 0. Where the free unknowns are real they are where
  what i is times in each unknown is 0, which is solved by the same rules. They are given beside the family (`real_in`).
  So each real solution is in a family that is real, as each solution is in a family, and is real in one with no i in it
  only where the numbers in that are.
"""

import sympy
from sympy.polys.orderings import grevlex
from sympy.polys.rings import ring

from . import ideals
from .sentences import Failed

# The most states the equations are split into, and the most families there are, as they are found and as they are written.
MOST_STATES, MOST_FAMILIES = 80, 24
# The most binary digits in a number whose root is let in a factor, less a 4 that it is times: it is taken apart into its primes.
MOST_BITS = 64

ZZ = sympy.ZZ
# The place of the letter before the unknowns, the root of a number.
ROOT = 0


class Unfinished(Exception):
    """The rules leave something that they do not solve."""


class Place:
    """Some of the solutions: where each of `equations` is 0 and none of `apart` is, and each unknown of `given`, by its
    place, is one polynomial over another in those that are not given. `root` is the number whose root is in them, or
    None."""

    def __init__(self, equations, apart, given=(), root=None):
        self.equations, self.apart, self.given, self.root = list(equations), dict.fromkeys(apart), dict(given), root

    def but(self, one, others, apart=(), root=None):
        """The same with others in the place of an equation."""
        return Place([own for own in self.equations if own != one] + list(others), [*self.apart, *apart], self.given,
                     root or self.root)

    def where_0(self, one, apart):
        """The same where a polynomial is 0 as well, and none of some others is."""
        return Place([*self.equations, one], apart, self.given, self.root)

    def with_its_root(self):
        """The same, with no root of a number where none of it has that in it."""
        def has_it(one):
            return any(product[ROOT] for product in one)
        those = [one for one in self.equations if has_it(one)]
        if self.root is None or len(those) > 1 or any(has_it(one) for both in self.given.values() for one in both):
            return self
        return Place([one for one in self.equations if one not in those], [one for one in self.apart if not has_it(one)], self.given)

    def giving(self, place, over, under):
        """The same where an unknown is `over` over `under`."""
        def put(quotient):
            made = [_put(one, place, over, under) for one in quotient]
            (first, count), (second, other) = made
            return _cancelled(first * _raised(under, other), second * _raised(under, count))
        given = {own: put(quotient) for own, quotient in self.given.items()}
        given[place] = _cancelled(over, under)
        return Place([_put(one, place, over, under)[0] for one in self.equations],
                     [_put(one, place, over, under)[0] for one in self.apart], given, self.root)

    def numerator(self, one):
        """What a polynomial in the unknowns is here, times what it is over."""
        for place, (over, under) in self.given.items():
            one = _put(one, place, over, under)[0]
        return one


def _put(one, place, over, under):
    """A polynomial with a quotient in the place of an unknown, times `under` to its degree in it, and that degree."""
    parts = _by_powers(one, place)
    count = max(parts, default=0)
    return sum((part * _raised(over, power) * _raised(under, count - power) for power, part in parts.items()), one.ring.zero), count


def _raised(one, count):
    # SymPy has no 0 to the power 0.
    return one ** count if count else one.ring.one


def _by_powers(one, place):
    """What each power of an unknown is times in a polynomial."""
    parts = {}
    for product, times in one.items():
        rest = product[:place] + (0,) + product[place + 1:]
        parts.setdefault(product[place], {})[rest] = times
    return {power: one.ring.from_dict(part) for power, part in parts.items()}


def _cancelled(over, under):
    over, under = over.cancel(under)
    return (-over, -under) if under.LC < 0 else (over, under)


def families(equations, typed):
    """The families of some polynomials in one ring, each to be 0 where none of `typed` is, as places whose equations have
    an end of values and do not factor; and beside each whether it is there for the real solutions of another."""
    own = _Worked(equations, typed)
    found = own.finished(Place(own.equations, own.typed))
    real = [one for place in found for one in own.real_in(place)]
    return own, own.apart([(place, False) for place in found] + [(place, True) for place in real])


class _Worked:
    def __init__(self, equations, typed):
        self.work = ideals.Work()
        self.ring, *_ = ring([sympy.Dummy() for _ in range(equations[0].ring.ngens + 1)], ZZ, grevlex)
        self.equations, self.typed = ([self._read(one) for one in those] for those in (equations, typed))

    def _read(self, one):
        return self.ring.from_dict({(0,) + product: times for product, times in one.clear_denoms()[1].set_ring(
            one.ring.clone(domain=ZZ)).items()}) if one else self.ring.zero

    def _factors(self, one):
        """The polynomials that a polynomial is made of by multiplying, each once."""
        times, found = self._taken_apart(one)
        if one != one.ring.ground_new(times) * sympy.prod([factor ** count for factor, count in found], one.ring.one):
            raise Failed("check-failed")
        return [factor for factor, _ in found]

    def _taken_apart(self, one):
        """A number and each factor with how many times it is there, where that is not too much work."""
        if one:
            self.work.take_factors(one)
        return one.factor_list()

    def finished(self, place):
        """The places a place comes apart into whose equations have an end of values and do not factor."""
        waiting, found, states = [place], [], 0
        while waiting:
            states += 1
            if states > MOST_STATES:
                raise Unfinished
            place = self._looked_at(waiting.pop())
            if place is None:
                continue
            split = self._split(place)
            if split is None:
                # What divides may have a factor in common only where the equations hold.
                place = Place(place.equations, place.apart, {at: self._shortest(place, *quotient)
                                                             for at, quotient in place.given.items()}, place.root)
                self._holds(place)
                found.append(place)
                if len(found) > MOST_FAMILIES:
                    raise Unfinished
            else:
                waiting += split
        return [place for place in found if all(self._left(place, place.numerator(one)) for one in self.typed)]

    def _looked_at(self, place):
        """A place with its equations put together, or None where nothing is in it."""
        found = ideals.basis(place.equations, self.work) if any(place.equations) else []
        if any(one.is_ground for one in found):
            return None
        apart = [ideals.reduced(one, found, self.work) for one in place.apart]
        if not all(apart):
            return None
        return Place(found, [factor for one in apart for factor in self._factors(one)], place.given, place.root)

    def _split(self, place):
        """The places that a place comes apart into by one step, or None where it is finished."""
        inside = {at for one in place.equations for product in one for at, count in enumerate(product) if count}
        alone = {at for one in place.equations for at, count in enumerate(one.LM) if count == sum(one.LM)}
        if inside <= alone:
            return self._by_values(place, sorted(inside)) if inside else None
        for one in place.equations:
            factors = self._factors(one)
            left = [factor for factor in factors if factor not in place.apart]
            if left != [one]:
                return [place.but(one, [factor]) for factor in left]
        return self._by_dividing(place) or self._by_a_root(place) or self._unfinished()

    @staticmethod
    def _unfinished():
        raise Unfinished

    def _by_values(self, place, inside):
        """The place for each factor of the polynomial whose roots its values are, or None where there is one, each value once."""
        values = self.values(place, inside)
        # With none of them there several times over.
        once = [ideals.in_ring(one, self.ring, at) for one, at in zip(values.own, inside)]
        if any(self._left(place, one) for one in once):
            return [Place([*place.equations, *once], place.apart, place.given, place.root)]
        factors = self._factors(ideals.in_ring(values.polynomial, self.ring, ROOT))
        if len(factors) == 1:
            return None
        u = sum((self.ring.gens[at] * int(weight) for at, weight in zip(inside, values.weights)), self.ring.zero)
        return [Place([*place.equations, factor.compose(self.ring.gens[ROOT], u)], place.apart, place.given, place.root)
                for factor in factors]

    def values(self, place, inside):
        """The values of the unknowns in its equations, which have an end, as ideals.py gives them."""
        only, *_ = ring([sympy.Dummy() for _ in inside], ZZ, grevlex)
        return ideals.points([only.from_dict({tuple(product[at] for at in inside): times for product, times in one.items()})
                              for one in place.equations], ideals.MOST_LEFT)

    def _by_dividing(self, place):
        """An unknown given by an equation of the first degree in it: the one that divides by the least."""
        found = []
        for one in place.equations:
            for at in range(ROOT + 1, self.ring.ngens):
                parts = _by_powers(one, at)
                if max(parts) == 1:
                    is_known = parts[1].is_ground or all(factor in place.apart for factor in self._factors(parts[1]))
                    size = len(parts[1]), sum(map(sum, parts[1])), len(one), at
                    found.append((not is_known, *size, len(found), one, parts))
        if not found:
            return None
        is_split, _, _, _, at, _, one, parts = min(found)
        times, rest = parts[1], parts.get(0, self.ring.zero)
        there = Place([own for own in place.equations if own != one], [*place.apart, *([times] if is_split else [])],
                      place.given, place.root).giving(at, -rest, times)
        return [there] + ([place.but(one, [times, rest])] if is_split else [])

    def _by_a_root(self, place):
        """An equation of the second degree in an unknown as two factors with the root of a number in them."""
        for one in place.equations:
            for at in range(ROOT + 1, self.ring.ngens):
                parts = _by_powers(one, at)
                if max(parts) != 2:
                    continue
                first, second, third = (parts.get(power, self.ring.zero) for power in (2, 1, 0))
                number, factors = self._taken_apart(second ** 2 - 4 * first * third)
                if any(count % 2 for _, count in factors) or int(number if number % 4 else number // 4).bit_length() > MOST_BITS:
                    continue
                square, outside = sympy.S.One, 1
                for prime, count in sympy.factorint(int(number)).items():
                    square, outside = square * prime ** (count % 2), outside * prime ** (count // 2)
                if place.root not in (None, square):
                    continue
                side = 2 * first * self.ring.gens[at] + second
                root = self.ring.gens[ROOT] * int(outside) * sympy.prod(
                    [factor ** (count // 2) for factor, count in factors], self.ring.one)
                if side ** 2 - 4 * first * one != root ** 2 // self.ring.gens[ROOT] ** 2 * int(square):
                    raise Failed("check-failed")
                known = [] if first.is_ground or all(factor in place.apart for factor in self._factors(first)) else [first]
                of_root = self.ring.gens[ROOT] ** 2 - int(square)
                ways = [side - root] if place.root is None else [side - root, side + root]
                return [place.but(one, [way, of_root], known, square) for way in ways] \
                    + [place.but(one, [part, second * self.ring.gens[at] + third]) for part in known]
        return None

    def _left(self, place, one):
        return ideals.reduced(one, place.equations, self.work) if one else one

    def _shortest(self, place, over, under):
        """A quotient as it is where the equations of a place hold."""
        (over, by), (under, by_under) = (ideals.divided(one, place.equations, self.work) for one in (over, under))
        over, under = _cancelled(over * by_under, under * by)
        if place.root is None or not any(product[ROOT] for one in (over, under) for product in one):
            return over, under
        # And with the root of a number for a number, so 1/(t + √2) is not (t − √2)/(t² − 2).
        self.work.take_factors(over)
        self.work.take_factors(under)
        field = sympy.QQ.algebraic_field(sympy.sqrt(place.root))
        root, inside = field.from_sympy(sympy.sqrt(place.root)), self.ring.clone(domain=field)
        over, under = (sum((inside.term_new((0,) + product[1:], root ** product[ROOT] * times) for product, times in one.items()),
                           inside.zero) for one in (over, under))
        over, under = over.cancel(under)
        over, under = (one.quo_ground(under.LC) for one in (over, under))
        rows = [[((power,) + product[1:], times) for product, number in one.items()
                 for power, times in enumerate(reversed(number.to_list()))] for one in (over, under)]
        whole = sympy.ilcm(1, *(times.denominator for one in rows for _, times in one))
        return tuple(self.ring.from_dict({product: int(times * whole) for product, times in one if times}) for one in rows)

    def _holds(self, place):
        """check-failed where a family does not solve an equation, whatever its free unknowns are."""
        if any(self._left(place, place.numerator(one)) for one in self.equations):
            raise Failed("check-failed")

    def asked(self, place):
        """What is not to be 0 in a family: what it divides by, and what is typed to be divided by."""
        those = [under for _, under in place.given.values()] + [place.numerator(one) for one in self.typed]
        return list(dict.fromkeys(factor for one in those for factor in self._factors(self._left(place, one))))

    def _imaginary(self, place):
        """What the root of a number below 0 is times in each unknown, over what is real where the free ones are."""
        found = []
        if place.root is None or place.root > 0:
            return found
        for over, under in place.given.values():
            over, under = (_by_powers(self._left(place, one), ROOT) for one in (over, under))
            # Over p + r·q, times p − r·q.
            found.append(over.get(1, self.ring.zero) * under.get(0, self.ring.zero)
                         - over.get(0, self.ring.zero) * under.get(1, self.ring.zero))
        return [one for one in found if self._left(place, one)]

    def real_in(self, place):
        """The families of the real solutions in a family with i in it."""
        times = self._imaginary(place)
        if not times:
            return []
        there = self.finished(Place([*place.equations, *times], self.asked(place), place.given, place.root))
        return [one for part in there for one in ([part] if not self._imaginary(part) else self.real_in(part))]

    def apart(self, found):
        """The families with none that lies in others. What is there for the real solutions of another is held only to those
        with no i in them, and is no reason to leave out one that is not."""
        kept = list(found)
        for one in found:
            place, is_of_another = one
            others = [other for other, is_there_for_it in kept if other is not place and (
                not self._imaginary(other) if is_of_another else not is_there_for_it)]
            if self._lies_in(place, others):
                kept.remove(one)
        return kept

    def _lies_in(self, one, others, is_root_put=False):
        """Whether every solution of a family is shown to be one of some others: of one of them, but for those where that
        divides by 0, and each of those of another."""
        one = one if is_root_put else one.with_its_root()
        if one.root is None:
            # Each of its parts may be in one with a root of a number, and with another sign of that.
            for root in {other.root for other in others if other.root}:
                with_it = Place([*one.equations, self.ring.gens[ROOT] ** 2 - root], self.asked(one), one.given, root)
                if all(self._lies_in(part, others, True) for part in self.finished(with_it)):
                    return True
        for other in others:
            if other.root is not None and other.root != one.root:
                continue
            given = [self.ring.gens[at] * under - over for at, (over, under) in other.given.items()]
            for way in (1, -1)[:2 if other.root else 1]:
                equations, nothing = ([self._left(one, one.numerator(_put(own, ROOT, way * self.ring.gens[ROOT], self.ring.one)[0]))
                                       for own in those] for those in ([*other.equations, *given], self.asked(other)))
                if not any(equations) and all(nothing) and all(
                        self._lies_in(part, others) for left in nothing if not left.is_ground
                        for part in self.finished(one.where_0(left, self.asked(one)))):
                    return True
        return False
