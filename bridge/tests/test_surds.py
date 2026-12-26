"""What exact arithmetic shows to be a root of a polynomial, and that it shows
nothing else to be one."""

import unittest

import sympy

from bridge import surds

X = sympy.Symbol("x")
I, PI = sympy.I, sympy.pi


def root(number, index):
    return sympy.root(sympy.sympify(number), index)


def polynomial(expression):
    return sympy.Poly(expression, X, domain="QQ")


def turned(size, angle):
    return size * (sympy.cos(angle) + I * sympy.sin(angle))


# Each a polynomial and a number that is a root of it.
ROOTS = [
    (X - 2, sympy.Integer(2)),
    (X**2 + 1, -I),
    (X**2 - 8, 2 * root(2, 2)),
    (X**11 - 2, turned(root(2, 11), 4 * PI / 11)),
    (X**15 + sympy.Rational(3, 5), turned(root(sympy.Rational(3, 5), 15), 7 * PI / 15)),
    (X**5 - 1, (root(5, 2) - 1) / 4 + I * root(root(5, 2) / 8 + sympy.Rational(5, 8), 2)),
    # Written with the principal root of a number below 0.
    (X**3 + 5, root(-5, 3)),
    # A cube root and 1 over it, real and not.
    (X**3 + X**2 + X + 2, -sympy.Rational(1, 3) + 2 / (3 * root(sympy.Rational(47, 2) + 3 * root(249, 2) / 2, 3))
     - root(sympy.Rational(47, 2) + 3 * root(249, 2) / 2, 3) / 3),
    (X**4 - 10 * X**2 + 1, root(5 + 2 * root(6, 2), 2)),
    (X**4 - 10 * X**2 + 1, root(2, 2) + root(3, 2)),
    (X**4 - X**2 + 5, turned(root(5, 4), sympy.atan(root(19, 2)) / 2)),
    (X**4 - 2 * X**2 + 5, turned(root(5, 4), -sympy.atan(2) / 2)),
    (2 * X**4 + 3 * X**2 + 7, turned(root(sympy.Rational(7, 2), 4), (PI - sympy.atan(root(47, 2) / 3)) / 2)),
    # √3, √5, √2 and √7, which are sums of powers of e^(πi/N).
    (X, root(3, 2) - 8 * sympy.sin(PI / 9) * sympy.sin(2 * PI / 9) * sympy.sin(4 * PI / 9)),
    (X, root(5, 2) - 1 - 4 * sympy.cos(2 * PI / 35) * sympy.cos(12 * PI / 35)
     + 4 * sympy.sin(2 * PI / 35) * sympy.sin(12 * PI / 35)),
    (X, root(2, 2) - 2 * sympy.cos(PI / 28) * sympy.cos(3 * PI / 14) + 2 * sympy.sin(PI / 28) * sympy.sin(3 * PI / 14)),
    (X, root(7, 2) - 2 * sympy.sin(2 * PI / 7) - 2 * sympy.sin(4 * PI / 7) - 2 * sympy.sin(8 * PI / 7)),
    # The size of a real number.
    (X - 1, sympy.Abs(root(2, 2) - 2, evaluate=False) + root(2, 2) - 1),
]


class SurdTests(unittest.TestCase):
    def test_a_function_is_undone_only_where_the_other_undoes_it(self):
        size, angle = root(2, 7), sympy.sin(2 * PI / 7)
        for function, of_imaginary, half in (
                (sympy.exp, True, False), (sympy.sinh, True, True), (sympy.tanh, True, True), (sympy.sin, False, True),
                (sympy.tan, False, True), (sympy.cos, False, False)):
            back = {sympy.exp: sympy.log, sympy.sinh: sympy.asinh, sympy.tanh: sympy.atanh, sympy.sin: sympy.asin,
                    sympy.tan: sympy.atan, sympy.cos: sympy.acos}[function]
            # The first is within the bound, and the others past it, one by little.
            for side, is_undone in ((size * angle, True), (size * 4, False),
                                    ((PI / 2 if half else PI) + sympy.Rational(1, 10**6), False)):
                number = size + I * side if of_imaginary else side + I * size
                for written in (function(number), function(number).expand(complex=True)):
                    with self.subTest(function=function, side=side, written=written):
                        self.assertIs(surds.is_zero(back(written, evaluate=False) - number), is_undone)

    def test_a_logarithm_is_that_of_its_primes(self):
        log = sympy.log
        for number in (log(4) - 2 * log(2), log(sympy.Rational(4, 9)) - 2 * log(2) + 2 * log(3),
                       log(2 * PI) - log(2) - log(PI), root(log(4), 7) - root(2, 7) * root(log(2), 7)):
            self.assertTrue(surds.is_zero(number))
            self.assertFalse(surds.is_zero(number + sympy.Rational(1, 10**40)))
        self.assertFalse(surds.is_zero(log(6) - log(2) - log(5)))

    def test_each_root_is_shown_to_be_one(self):
        for expression, number in ROOTS:
            with self.subTest(expression=expression, number=number):
                self.assertLess(abs(sympy.N(expression.subs(X, number), 30)), sympy.Rational(1, 10**20))
                self.assertTrue(surds.is_root(polynomial(expression), number))

    def test_no_number_that_is_not_a_root_is_shown_to_be_one(self):
        near = sympy.Rational(1, 10**60)
        for expression, number in ROOTS:
            for wrong in (number + near, number - near / 3, number + near * I, number + root(2, 7) * near):
                with self.subTest(expression=expression, wrong=wrong):
                    self.assertFalse(surds.is_root(polynomial(expression), wrong))
            with self.subTest(expression=expression, number=number):
                self.assertFalse(surds.is_root(polynomial(expression + near), number))

    def test_the_root_of_another_branch_is_not_taken_for_it(self):
        # The principal cube root of −8 is 1 + √3i, and the real fourth root of
        # 4 is √2 and not −√2.
        self.assertFalse(surds.is_root(polynomial(X + 2), sympy.Pow(-8, sympy.Rational(1, 3), evaluate=False)))
        self.assertTrue(surds.is_root(polynomial(X**2 - 2 * X + 4), sympy.Pow(-8, sympy.Rational(1, 3), evaluate=False)))
        self.assertFalse(surds.is_root(polynomial(X), root(4, 4) + root(2, 2)))
        # √((1 − √2)²) is √2 − 1.
        square = sympy.Pow((1 - root(2, 2))**2, sympy.Rational(1, 2), evaluate=False)
        self.assertFalse(surds.is_root(polynomial(X), square - 1 + root(2, 2)))
        self.assertFalse(surds.is_root(polynomial(X - 1), sympy.Abs(root(2, 2) - 2, evaluate=False) - root(2, 2) + 3))

    def test_a_number_divided_by_one_that_is_0_shows_nothing(self):
        nothing = root(5 + 2 * root(6, 2), 2) - root(2, 2) - root(3, 2)
        over = sympy.Mul(nothing, sympy.Pow(nothing, -1, evaluate=False), evaluate=False)
        self.assertFalse(surds.is_root(polynomial(X - 1), over))
        zero = sympy.Pow(0, -1, evaluate=False)
        self.assertFalse(surds.is_root(polynomial(X), sympy.Mul(0, zero, evaluate=False)))

    def test_what_the_letters_do_not_show_and_what_is_written_another_way_is_not_shown(self):
        hidden = root(6, 2) - root(2 + root(3, 2), 2) * (3 - root(3, 2))
        self.assertLess(abs(sympy.N(hidden, 30, chop=True)), sympy.Rational(1, 10**20))
        for expression, number in ((X, hidden), (X - 1, sympy.sin(1)**2 + sympy.cos(1)**2), (X, sympy.log(2)),
                                   (X**2 - 2, sympy.Symbol("a")), (X**1009 - 2, root(2, 1009) * root(-1, 1009)**2)):
            with self.subTest(number):
                self.assertFalse(surds.is_root(polynomial(expression), number))

    def test_a_name_is_a_letter_too_and_what_is_0_with_it_is_0_at_every_value_of_it(self):
        a, b = sympy.symbols("a b")
        eleventh, third = turned(root(a / b, 11), 4 * PI / 11), root(1 + root(a, 2), 3)
        for value in (b * eleventh**11 - a, (1 - 1 / third) * third - third + 1, root(a, 4)**2 - root(a, 2)):
            with self.subTest(value):
                self.assertTrue(surds.is_zero(value))
        # Cardano's, whose ∛(54a + √(2916a² + 2916)) is under a line and has numbers
        # of its own under each root.
        for value in sympy.solveset(X**3 + 3 * X + 2 * a, X, sympy.S.Complexes):
            with self.subTest(value):
                self.assertTrue(surds.is_zero(value**3 + 3 * value + 2 * a))
        # √(a²) is −a at −1, and ln a and |a| are not written with roots.
        for value in (root(a**2, 2) - a, root(a * b, 2) - root(a, 2) * root(b, 2), sympy.log(a) - sympy.log(a, 10),
                      sympy.Abs(a) - a, a, 1 / a):
            with self.subTest(value):
                self.assertFalse(surds.is_zero(value))

    def test_a_number_no_equation_is_about_has_a_letter_of_its_own(self):
        e, two = sympy.E, root(2, 2)
        seventh = turned(1, 2 * PI / 7)
        shown = [(PI, root(PI, 7)), (-PI, -root(PI, 7)), (1 / PI, root(PI, 7)**-1), (e, sympy.exp(sympy.Rational(1, 7))),
                 (sympy.log(2), root(sympy.log(2), 7)), (sympy.sin(1), root(sympy.sin(1), 7)),
                 (sympy.exp(1 + two), sympy.exp((1 + two) / 7)), (2**two, 2**(two / 7)), (PI * two, root(PI * two, 7)),
                 (PI - 4, -root(4 - PI, 7)), (sympy.cos(PI / 7), root(sympy.cos(PI / 7), 7))]
        for number, one in shown:
            for turn in range(3):
                with self.subTest(number=number, turn=turn):
                    self.assertTrue(surds.is_zero((one * seventh**turn)**7 - number))
                    # Of the number beside it, and of a power beside it.
                    self.assertFalse(surds.is_zero((one * seventh**turn)**7 - number - sympy.Rational(1, 10**60)))
                    self.assertFalse(surds.is_zero((one * seventh**turn)**6 - number))

    def test_a_number_is_not_shown_to_be_0_that_is_not_or_that_divides_by_0(self):
        i, two = I, root(2, 2)
        hidden = root(5 + 2 * root(6, 2), 2) - two - root(3, 2)
        for number in (PI - sympy.Rational(355, 113), sympy.E - PI, root(PI, 2) - root(PI, 3), sympy.exp(I) - 1,
                       # e^(2πi/7), written so, is not the seventh root of 1.
                       sympy.exp(2 * PI * i / 7) - 1, sympy.Pow(2, 1 + i, evaluate=False) - 2,
                       PI * sympy.Pow(hidden, -1, evaluate=False) * hidden, sympy.Symbol("a") * two, sympy.nan, sympy.zoo,
                       sympy.Float(1) - 1 + sympy.Float("1e-40"), sympy.log(hidden, evaluate=False)):
            with self.subTest(number):
                self.assertFalse(surds.is_zero(number))
        self.assertTrue(surds.is_zero(sympy.S.Zero))


if __name__ == "__main__":
    unittest.main()
