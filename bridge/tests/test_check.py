"""The check a root and an antiderivative pass before they are given: by
simplifying, or, where SymPy cannot simplify the difference to 0, at points
drawn from the generator passed in, to the stated tolerance; a wrong result
put in SymPy's place is caught either way, and the reply says how the result
was checked."""

import unittest

import sympy

from bridge import check, coding, decimals, isolate, operations, roots, rows, sentences, surds
from bridge.tests import patch, replies
from bridge.tests.test_coding import request

X = sympy.Symbol("x")


class Fixed:
    """A generator that draws the same point every time."""

    def __init__(self, point):
        self.point = point

    def draw(self):
        return self.point


def checked(structure, how):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"%s"}'
            % (structure, how)).encode("utf-8")


class PointsTests(unittest.TestCase):
    def test_the_same_seed_draws_the_same_points_each_from_minus_two_to_two_and_not_on_one_grid(self):
        first, second = check.Points(check.SEED), check.Points(check.SEED)
        drawn = [first.draw() for _ in range(200)]
        self.assertEqual(drawn, [second.draw() for _ in range(200)])
        self.assertNotEqual(drawn[:10], [check.Points(check.SEED + 1).draw() for _ in range(10)])
        self.assertTrue(all(-2 <= point <= 2 for point in drawn))
        self.assertGreater(len(set(drawn)), 150)
        self.assertGreater(sum(1 for point in drawn if not (point * 1000).is_Integer), 190)


class NumericTests(unittest.TestCase):
    def test_a_difference_zero_only_at_thousandths_is_not_zero(self):
        self.assertFalse(check.numerically_zero(sympy.sin(1000 * sympy.pi * X), check.Points(check.SEED)))

    def test_a_value_is_0_throughout_at_single_values_or_neither_is_shown(self):
        a, b = sympy.symbols("a b")
        size = sympy.sqrt(a ** 2)
        for value, wanted in ((a ** 2 - b, False), ((a + b) ** 2 - a ** 2 - 2 * a * b - b ** 2, True), (size - a, None), (size ** 2 - a ** 2, True),
                              (size + 1, False), (size - 1, False), (sympy.exp(2 * sympy.log(a)) - a ** 2, True), (sympy.log(a) - 1, False),
                              (sympy.sqrt(a) - 2, False), (sympy.sqrt(a) * b, False), (sympy.log(a) + sympy.log(-a), None), (sympy.atan(a) + sympy.atan(1 / a), False),
                              (sympy.atan(a - 1) + sympy.atan(1 / (a - 1)) - sympy.pi / 2, None), (rows.OddRoot(a, sympy.Integer(3)) - 1, False),
                              (sympy.sqrt(a - 1) - sympy.sqrt((a - 1) ** 2) / sympy.sqrt(a - 1), None)):
            with self.subTest(value):
                self.assertIs(check.is_zero_throughout(value), wanted)

    def test_what_has_a_break_is_as_the_records_say(self):
        a, b = sympy.symbols("a b", real=True)
        above = sympy.Symbol("c", positive=True)
        for value, wanted in ((sympy.log(above), True), (sympy.log(a), False), (sympy.sqrt(a ** 2 + 1), True), (sympy.sqrt(a), False),
                              (sympy.asin(sympy.exp(-a ** 2 - 1) / 2), False), (sympy.acosh(a ** 2 + 2), True), (sympy.acosh(a ** 2 + 1), False),
                              (sympy.Abs(a), False), (sympy.Abs(a ** 2 + 1) + a, True), (rows.OddRoot(a, sympy.Integer(3)), False),
                              (sympy.atan(a * b), True), (sympy.atan(1 / a), False), (sympy.atan(sympy.tan(a)), False), (sympy.asinh(1 / above), True),
                              (sympy.gamma(above), False)):
            with self.subTest(value):
                self.assertIs(check._has_no_break(value), wanted)

    def test_a_difference_is_zero_within_the_tolerance_at_the_points_drawn(self):
        points = check.Points(check.SEED)
        self.assertTrue(check.numerically_zero(sympy.sin(X) ** 2 + sympy.cos(X) ** 2 - 1, points))
        self.assertFalse(check.numerically_zero(sympy.sin(X) ** 2 + sympy.cos(X) ** 2 - 1 + sympy.Rational(1, 10**19),
                                                points))
        # At a point where SymPy can tell the value is not zero, it fails
        # however small.
        self.assertFalse(check.numerically_zero(X * sympy.Rational(1, 10**22), points))
        self.assertFalse(check.numerically_zero(sympy.Rational(1, 10**21), points))

    def test_the_points_come_from_the_generator_passed_in(self):
        self.assertTrue(check.numerically_zero(X - 1, Fixed(sympy.Integer(1))))
        self.assertFalse(check.numerically_zero(X - 1, Fixed(sympy.Integer(2))))

    def test_a_point_with_no_finite_value_is_passed_over_and_a_difference_with_none_fails(self):
        self.assertFalse(check.numerically_zero(1 / (X - 1), Fixed(sympy.Integer(1))))
        self.assertFalse(check.numerically_zero(sympy.zoo, check.Points(check.SEED)))


class SidesTests(unittest.TestCase):
    def test_two_that_are_the_same_where_their_names_are_above_0_alone_are_not_the_same_on_each_side(self):
        a, b, c, d = sympy.symbols("a b c d")
        for one, other in ((sympy.sqrt(X ** 2), X), (a, sympy.sqrt(a ** 2)), (sympy.sqrt(X * a), sympy.sqrt(X) * sympy.sqrt(a)),
                           (sympy.sqrt(a ** 2) + b + c + d + X, a + b + c + d + X), (abs(X - 5), 5 - X)):
            with self.subTest((one, other)):
                self.assertFalse(check.same_on_each_side(one, other, X, check.Points(check.SEED)))
                self.assertTrue(check.same_on_each_side(one, one + 0, X, check.Points(check.SEED)))

    def test_a_point_where_the_line_is_not_real_or_the_slope_has_no_value_is_passed_over(self):
        points = check.Points(check.SEED)
        self.assertTrue(check.same_on_each_side(sympy.sqrt(X ** 2) / sympy.sqrt(X), sympy.sqrt(X), X, points))
        self.assertTrue(check.same_on_each_side(sympy.zoo * X, sympy.sqrt(X), X, points))

    def test_two_with_one_value_at_each_number_are_tried_at_no_point(self):
        state = check.Points(check.SEED).state
        points = check.Points(state)
        self.assertTrue(check.same_on_each_side(sympy.tan(X) ** 2 + 1, 1 / sympy.cos(X) ** 2, X, points))
        self.assertEqual(points.state, state)

    def test_every_choice_of_sides_is_tried_of_four_names_and_each_alone_of_more(self):
        self.assertEqual(len(set(check.sides(4))), 16)
        five = check.sides(5)
        self.assertEqual((len(set(five)), {sum(each) for each in five}), (12, {5, 3, -5, -3}))


class ReplyTests(unittest.TestCase):
    def setUp(self):
        # These are of what a route's own check refuses. Solve's method would answer in the refusal's place.
        alone = patch.routes_alone()
        alone.__enter__()
        self.addCleanup(alone.__exit__, None, None, None)

    def test_a_result_says_how_it_was_checked(self):
        self.assertEqual(replies.reply(request('["eq",["mul",2,"x"],4]', "solve", '"x"')),
                         checked('["eq","x",2]', "symbolically"))
        self.assertEqual(replies.reply(request('["pow","x",2]', "differentiate", '"x"')),
                         checked('["mul",2,"x"]', "no"))
        # sin²x, an antiderivative of sin 2x other than SymPy's, differs from
        # it by a difference that holds x; with simplifying made to fail, it
        # is checked at points.
        with patch.attribute(check, "simplified_to_zero", lambda _: False):
            with patch.attribute(sympy, "integrate", lambda *_: sympy.sin(X) ** 2):
                self.assertEqual(replies.reply(request('["sin",["mul",2,"x"]]', "integrate", '"x"')),
                                 checked('["pow",["sin","x"],2]', "numerically"))
            # A root is shown by exact arithmetic without it, and with that made
            # to fail too is not given: a difference with no name in it is never
            # checked at points.
            self.assertEqual(replies.reply(request('["eq",["mul",2,"x"],4]', "solve", '"x"')),
                             checked('["eq","x",2]', "symbolically"))
            with patch.attribute(surds, "is_root", lambda *_: False):
                self.assertEqual(replies.reply(request('["eq",["mul",2,"x"],4]', "solve", '"x"')),
                                 coding.failure("check-failed"))

    def test_roots_with_no_exact_form_to_write_are_decimals_each_checked_at_points(self):
        # x³ − 3x + 1 = 0 has three real roots, which SymPy writes with the
        # real and imaginary parts of cube roots of complex numbers.
        reply = replies.reply(request('["eq",["add",["pow","x",3],["mul",-3,"x"],1],0]', "solve", '"x"'))
        self.assertEqual(reply, b'{"version":6,"forms":[{"expression":["list",'
                                b'["eq","x",["decimal",-187938524157181676810821855465,29]],'
                                b'["eq","x",["decimal",347296355333860697703433253539,30]],'
                                b'["eq","x",["decimal",153208888623795607040478530111,29]]],'
                                b'"approximate":true}],"checked":"numerically"}')
        checks = check.Checks(check.Points(check.SEED))
        cubic = sympy.Eq(X ** 3 - 3 * X + 1, 0)
        operations.work("solve", cubic, [X], checks, cubic)
        self.assertEqual(checks.passed, ["numerically"] * 3)
        # Each of x⁴ + x + 1 = 0's roots is a nested radical past the length
        # given exactly; they are complex decimals.
        reply = replies.reply(request('["eq",["add",["pow","x",4],"x",1],0]', "solve", '"x"'))
        self.assertIn(b'["eq","x",["add",["decimal",-727136084491196839976675658675,30],'
                      b'["mul",["decimal",-430014288329715776416519858396,30],["constant","i"]]]]', reply)
        self.assertTrue(reply.endswith(b'"approximate":true}],"checked":"numerically"}'))
        for part in (b'"re"', b'"im"', b"failed"):
            self.assertNotIn(part, reply)

    def test_a_decimal_of_a_polynomials_root_is_given_only_where_it_is_shown_to_be_one(self):
        steep = sympy.Poly(sympy.prod(X - 100 * place for place in range(1, 6)) - 1, X, domain="QQ")
        checks = check.Checks(check.Points(check.SEED))
        for _, decimal, _, shown in isolate.roots(steep, 30):
            self.assertEqual(checks.decimal_of_a_root(steep, shown, decimal), decimal)
            for way in (-1, 1):
                with self.assertRaises(sentences.Failed):
                    checks.decimal_of_a_root(steep, shown, decimal + way * decimals.last_place(decimal))
        self.assertEqual(checks.passed, ["numerically"] * 5)
        # A root of a polynomial that is no factor of the equation's.
        other = sympy.Poly(X**3 - 3 * X + 1, X, domain="QQ")
        _, decimal, _, shown = isolate.roots(other, 30)[0]
        with self.assertRaises(sentences.Failed):
            checks.decimal_of_a_root(steep, shown, decimal)

    def test_a_wrong_decimal_of_a_steep_polynomial_in_isolates_place_is_not_given(self):
        def off(whole, digits):
            return [(root, decimal + decimals.last_place(decimal), times, shown)
                    for root, decimal, times, shown in right(whole, digits)]
        right = isolate.roots
        equation = '["eq",["add",["pow","x",5],["mul",-1500,["pow","x",4]],["mul",850000,["pow","x",3]],' \
            '["mul",-225000000,["pow","x",2]],["mul",27400000000,"x"]],1200000000001]'
        self.assertIn(b'"forms"', replies.reply(request(equation, "solve", '"x"')))
        with patch.attribute(isolate, "roots", off):
            self.assertEqual(replies.reply(request(equation, "solve", '"x"')), coding.failure("check-failed"))

    def test_a_decimal_root_that_is_not_one_is_not_given(self):
        checks = check.Checks(check.Points(check.SEED))
        with self.assertRaises(sentences.Failed):
            checks.decimal_root(X ** 3 - 3 * X + 1, X, sympy.Float("0.35", 30))
        self.assertEqual(checks.decimal_root(X ** 2 - 2, X, sympy.sqrt(2).evalf(30)), sympy.sqrt(2).evalf(30))
        # Where the difference is steep, 30 digits of a root leave more than
        # TOLERANCE: the root passes as far as its last digit accounts for
        # what is left, and one that is 3 out in that digit does not.
        steep = X ** 5 - 2 * (1000 * X - 1) ** 2
        root = sympy.Float("125.991438318411148001609694453", 30)
        self.assertGreater(abs(sympy.N(steep.subs(X, root), 50)), check.TOLERANCE)
        self.assertEqual(checks.decimal_root(steep, X, root), root)
        real = sympy.Float("-62.9967191592055740020548472263", 30)
        apart = real + sympy.Float("109.112363600990786644796899563", 30) * sympy.I
        self.assertEqual(checks.decimal_root(steep, X, apart), apart)
        self.assertEqual(checks.decimal_root(steep, X, sympy.Float("125.9914383184111480", 19)),
                         sympy.Float("125.9914383184111480", 19))
        for wrong in (sympy.Float("125.991438318411148001609694456", 30), sympy.Float("125.9914383184111483", 19),
                      real + sympy.Float("109.112363600990786644796899566", 30) * sympy.I):
            with self.subTest(wrong):
                with self.assertRaises(sentences.Failed):
                    checks.decimal_root(steep, X, wrong)
        with self.assertRaises(sentences.Failed):
            checks.decimal_root(1 / X, X, sympy.Float(0, 30))
        # A decimal beside a pole is no root, on whichever side of its last
        # digit the pole is, nor one with the pole at that digit.
        one = sympy.Float("1.00000000000000000000000000000", 30)
        for pole in (sympy.Rational(10000000000000000000000000000049, 10**31),
                     sympy.Rational(9999999999999999999999999999951, 10**31), 1 + sympy.Rational(1, 10**29)):
            with self.subTest(pole):
                with self.assertRaises(sentences.Failed):
                    checks.decimal_root(1 / (X - pole), X, one)

    def test_the_points_a_check_draws_are_the_generators_it_is_given(self):
        # With simplifying and exact arithmetic made to fail, the root 1/(a − 1) of
        # (a² − 1)x = a + 1 is checked at points: the seeded ones pass, and a
        # generator that only draws 1, where the difference has no value,
        # never does.
        a = sympy.Symbol("a")
        difference, root = (a ** 2 - 1) * X - (a + 1), 1 / (a - 1)
        with patch.attribute(check, "simplified_to_zero", lambda _: False), \
                patch.attribute(surds, "is_zero", lambda _: False):
            seeded = check.Checks(check.Points(check.SEED))
            self.assertEqual(seeded.root(difference, X, root), root)
            self.assertEqual(seeded.how(), "numerically")
            with self.assertRaises(sentences.Failed):
                check.Checks(Fixed(sympy.Integer(1))).root(difference, X, root)

    def test_a_result_off_by_a_little_is_not_given(self):
        # Each differs from a right answer by less than the tolerance, by a
        # number SymPy knows is not zero.
        for equation, near in (('["eq",["add",["pow","x",2],["mul",-2,"x"],1],0]', 1 + sympy.Rational(1, 10**11)),
                               ('["eq","x",0]', sympy.Rational(1, 10**21))):
            difference = X**2 - 2 * X + 1 if near > 1 else X
            with self.assertRaises(sentences.Failed):
                check.Checks(check.Points(check.SEED)).root(difference, X, near)
            # The equation's own root is given, from the polynomial.
            right = replies.reply(request(equation, "solve", '"x"'))
            with patch.attribute(roots, "_solveset", lambda *_, near=near: sympy.FiniteSet(near)):
                self.assertEqual(replies.reply(request(equation, "solve", '"x"')), right)
        # One with no such polynomial has no other answer.
        near = sympy.pi + sympy.Rational(1, 10**21)
        with patch.attribute(roots, "_solveset", lambda *_: sympy.FiniteSet(near)):
            self.assertEqual(replies.reply(request('["eq","x",["constant","pi"]]', "solve", '"x"')),
                             coding.failure("check-failed"))
        # One that nothing shows to be exact, or to be no root, is given as its decimal.
        with patch.attribute(surds, "is_zero", lambda _: False), \
                patch.attribute(check, "simplified_to_zero", lambda _: False):
            for equation in ('["eq","x",["constant","pi"]]', '["eq",["ln","x"],["sqrt",2]]'):
                reply = replies.reply(request(equation, "solve", '"x"'))
                self.assertIn(b'"approximate":true}],"checked":"numerically"', reply)
        with patch.attribute(sympy, "integrate", lambda *_: X ** 2 / 2 + X / 10**21):
            self.assertEqual(replies.reply(request('"x"', "integrate", '"x"')), coding.failure("check-failed"))
        # A difference that keeps a name, and is small at every point.
        with patch.attribute(sympy, "integrate", lambda *_: X ** 2 / 2 + X ** 2 / 10**21):
            self.assertEqual(replies.reply(request('"x"', "integrate", '"x"')), coding.failure("check-failed"))
        a = sympy.Symbol("a")
        with patch.attribute(sympy, "solveset", lambda *_: sympy.FiniteSet(a * (1 + sympy.Rational(1, 10**21)))):
            equation = '["eq",["add",["pow","x",2],"x"],["add",["pow","a",2],"a"]]'
            self.assertEqual(replies.reply(request(equation, "solve", '"x"')), coding.failure("check-failed"))

    def test_a_wrong_root_or_antiderivative_in_sympys_place_is_not_given(self):
        def wrong_roots(*_):
            return sympy.FiniteSet(-2, 3)

        def wrong_antiderivative(*_):
            return X ** 3
        for symbolic in (True, False):
            with self.subTest(symbolic=symbolic):
                with patch.attribute(check, "simplified_to_zero",
                                     check.simplified_to_zero if symbolic else (lambda _: False)):
                    # Of a polynomial the right ones are given in their place.
                    square = request('["eq",["pow","x",2],4]', "solve", '"x"')
                    right = replies.reply(square)
                    self.assertIn(b'["list",["eq","x",-2],["eq","x",2]]', right)
                    with patch.attribute(roots, "_solveset", wrong_roots):
                        self.assertEqual(replies.reply(square), right)
                    for owner, name, equation in (
                            (roots, "_solveset", '["eq",["pow","x",2],["constant","pi"]]'),
                            (sympy, "solveset", '["eq",["add",["pow","x",2],"x"],"a"]')):
                        with patch.attribute(owner, name, wrong_roots):
                            self.assertEqual(replies.reply(request(equation, "solve", '"x"')),
                                             coding.failure("check-failed"))
                    with patch.attribute(sympy, "integrate", wrong_antiderivative):
                        self.assertEqual(replies.reply(request('["pow","x",2]', "integrate", '"x"')),
                                         coding.failure("check-failed"))


if __name__ == "__main__":
    unittest.main()
