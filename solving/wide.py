"""Polynomial equations that have no end of solutions, drawn at random from a seed, two to four unknowns, for the judges in
meets.py and spread.py.

They are products that share a factor or do not, two equations with a curve and points in common, one equation of the first
degree in an unknown, squares that differ by a number times another square, two that add to 0 where an unknown is a real
number over one that is not but at some numbers, products typed as many factors, for lists about as long as are given,
equations of a 2 by 2 matrix, and some drawn term by term. Some are then put inside something larger, multiplied out or
not, divided by what is 0 at some of their solutions, or put a sum of unknowns in the place of one.

Each is a kind, a structure in the encoded form and the unknowns in the order they are asked for.
"""

import random
from fractions import Fraction

from . import curves
from .curves import _by, _plus

KINDS = (("products", 5), ("a curve and points", 5), ("one unknown over", 5), ("squares", 4), ("matrices", 6), ("divided", 5),
         ("turned", 4), ("within", 5), ("open term by term", 3), ("i beneath a bar", 2), ("many", 3))
MOST_TERMS = 30
# How many unknowns there are, where it is not two or three.
OF = {"one unknown over": (2, 2, 2, 3, 3, 4), "i beneath a bar": (3,), "many": (4,)}


def drawn(seed, count):
    """`count` systems of a seed."""
    draws = random.Random(seed)
    names = [name for name, times in KINDS for _ in range(times)]
    return [_Wide(draws, draws.choice(names)).system() for _ in range(count)]


class _Wide(curves._Drawn):
    def __init__(self, draws, kind):
        super().__init__(draws, kind)
        self.count = 4 if kind == "matrices" else draws.choice(OF.get(kind, (2, 2, 3)))
        self.names = list(("a", "b", "c", "d") if kind == "matrices" else curves.UNKNOWNS[:self.count])

    def system(self):
        rows = self._matrices() if self.kind == "matrices" else self._many() if self.kind == "many" else self._written()
        self.draws.shuffle(rows)
        names = list(self.names)
        if self.draws.random() < .2:
            self.draws.shuffle(names)
        return self.kind, ["system", *rows] if len(rows) > 1 else rows[0], names

    def _small(self):
        """A polynomial of the first degree, or a short one of the second."""
        draws = self.draws
        some = draws.sample(range(self.count), draws.choice((1, 1, 2)))
        found = self._of(draws.choice((0, 0, 1, -1, 2, -3, Fraction(1, 2))))
        for place in some:
            one = _by(self._of(draws.choice((1, 1, 1, -1, 2, 3))), self._unknown(place))
            found = _plus(found, _by(one, self._unknown(draws.randrange(self.count))) if draws.random() < .3 else one)
        return found if any(map(any, found)) else self._unknown(some[0])

    def _product(self, count):
        found = self._of(1)
        for _ in range(count):
            found = _by(found, self._small())
        return found

    def _equations(self):
        draws = self.draws
        kind = self.kind if self.kind not in ("divided", "turned", "within") else draws.choice(
            ("products", "a curve and points", "one unknown over", "squares"))
        if kind == "products":
            shared, count = self._small(), draws.choice((1, 1, 2))
            return [_by(shared, self._product(draws.choice((0, 1, 1, 2)))) if draws.random() < .7 else self._product(2)
                    for _ in range(count)]
        if kind == "a curve and points":
            shared = self._small()
            shared = _by(shared, shared) if draws.random() < .2 else shared
            return [_by(shared, self._small()) for _ in range(self.count)]
        if kind == "one unknown over":
            first, second = draws.sample(range(self.count), 2)
            over = _plus(self._of(draws.randint(-3, 3)), self._unknown(second)) if draws.random() < .7 else self._small()
            found = [_plus(_by(self._unknown(first), over), self._small())]
            return found + ([_by(over, self._small())] if draws.random() < .3 and self.count > 2 else [])
        if kind == "squares":
            one, other = self._small(), self._small()
            times = draws.choice((1, 1, -1, -1, 2, 3, -2, Fraction(1, 4), 5))
            found = _plus(_by(one, one), _by(self._of(-times), _by(other, other)))
            found = found or self._small()
            return [_by(found, self._small()) if draws.random() < .3 else found] \
                + ([_by(self._small(), self._small())] if draws.random() < .3 and self.count > 2 else [])
        if kind == "i beneath a bar":
            # (x·(y + …) + 1)² + (x·(z + …))² = 0: x is −1/(y + … ± i·(z + …)), and is real where z + … is 0.
            first, *others = map(self._unknown, draws.sample(range(self.count), 3))
            one, other = (_by(first, _plus(_by(self._of(draws.choice((1, 1, -1, 2))), own), self._of(draws.randint(-2, 2)))) for own in others)
            one = _plus(one, self._of(draws.choice((1, -1, 2, 3))))
            return [_plus(_by(one, one), _by(self._of(draws.choice((1, 1, 2, 4))), _by(other, other)))]
        return [self._polynomial(draws.choice((1, 2, 2)), .3) for _ in range(draws.choice((1, 1, 2)))]

    def _written(self):
        draws, found = self.draws, []
        for _ in range(20):
            found = [one for one in self._equations() if one and len(one) <= MOST_TERMS and any(map(any, one))]
            if found:
                break
        if self.kind == "turned":
            found = self._turned(found)
        inside = {}
        if self.kind == "within":
            place, other = draws.sample(range(self.count), 2)
            own, beside = self.names[place], self.names[other]
            inside[place] = draws.choice((["mul", own, beside], ["add", own, beside], ["div", own, beside], ["pow", own, 2],
                                          ["div", own, ["add", beside, 1]], ["add", ["pow", own, 2], ["mul", -1, beside]],
                                          ["div", 1, own], ["mul", own, ["add", own, -1]]))
        rows = [self._row(one, inside) for one in found]
        if self.kind == "divided":
            place = draws.randrange(len(rows))
            _, left, right = rows[place]
            under = self._sum(sorted(self._small().items(), reverse=True))
            rows[place] = draws.choice((
                ["eq", ["div", left, under], ["div", right, under]], ["eq", ["div", ["add", left, ["mul", -1, right]], under], 0],
                ["eq", ["add", left, ["mul", 0, ["pow", under, -1]]], right], ["eq", ["add", left, ["div", under, under]], ["add", right, 1]]))
        return rows

    def _many(self):
        """Two products, each with two or three factors of each of two unknowns, typed as they are: 16 to 36 parts of a list."""
        draws, rows = self.draws, []
        for names in (self.names[:2], self.names[2:]):
            factors = [["add", name, -number] for name in names for number in draws.sample(range(-5, 6), draws.choice((2, 2, 3)))]
            draws.shuffle(factors)
            rows.append(["eq", ["mul", *factors], 0])
        return rows

    def _matrices(self):
        """An equation of a matrix with four unknowns, an equation for each of its entries."""
        draws = self.draws
        x = [["a", "b"], ["c", "d"]]

        def numbers(most=2):
            return [[draws.randint(-most, most) for _ in range(2)] for _ in range(2)]
        one, other = numbers(), numbers()
        if draws.random() < .5:
            # One with no inverse.
            one[1] = [draws.randint(-1, 2) * entry for entry in one[0]]
        same, none, by = [[1, 0], [0, 1]], [[0, 0], [0, 0]], draws.choice((1, 1, -1, 2, 4, -3))
        many = [[by * entry for entry in row] for row in same]
        square = _of_two(x, x)
        left, right = draws.choice((
            lambda: (square, many), lambda: (square, none), lambda: (square, [[["mul", by, entry] for entry in row] for row in x]),
            lambda: (_of_two(one, x), _of_two(x, one)), lambda: (_of_two(one, x), _of_two(x, other)), lambda: (_of_two(one, x), none),
            lambda: (_of_two(_of_two(x, one), x), x), lambda: (square, one), lambda: (_of_two(_of_two(x, one), x), none),
            lambda: (_of_two(square, x), draws.choice((none, same, x, many))),
            lambda: (_of_two(x, [["a", "c"], ["b", "d"]]), draws.choice((none, same)))))()
        found = [["eq", *sides] for its, beside in zip(left, right) for sides in zip(its, beside)]
        if draws.random() < .3:
            found.append(["eq", ["add", "a", "d"], draws.choice((0, 0, 1))])
        return found


def _of_two(one, other):
    return [[["add", ["mul", row[0], other[0][column]], ["mul", row[1], other[1][column]]] for column in range(2)] for row in one]
