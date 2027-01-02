"""Polynomial equations in several unknowns, asked as the app asks them (bridge/polynomials.py), and the count of their
solutions (bridge/ideals.py)."""

import json
import unittest

import sympy
from sympy.polys.orderings import grevlex
from sympy.polys.rings import ring

import bridge
from bridge import check, ideals, polynomials, state
from bridge.sentences import Failed
from bridge.tests import patch
from bridge.tests.test_state import stopped
from bridge.tests.test_systems import asked, eq, request, solved

ONE, X, Y, Z = "1", '"x"', '"y"', '"z"'
XY = '["mul","x","y"]'


def total(*terms):
    return '["add",%s]' % ",".join(map(str, terms))


def power(of, count):
    return '["pow",%s,%d]' % (of, count)


def over(one, other):
    return '["div",%s,%s]' % (one, other)


def by(times, of):
    return '["mul",%s,%s]' % (times, of)


CIRCLE = total(power(X, 2), power(Y, 2))
NO_END = "no-end-of-solutions"


def found(rows, unknowns="xy"):
    """Each solution in short; or the sentence."""
    said = asked(rows, unknowns)
    if isinstance(said, str):
        return said
    replied, = json.loads(bridge.reply(request(rows, unknowns)))["cases"]
    if "failed" in replied:
        return replied["failed"]
    form = replied["forms"][0]["expression"]
    return [solved(one) for one in (form[1:] if form[0] == "list" else [form])]


def failed(work):
    try:
        work()
    except Failed as failed:
        return failed.key
    return None


def refused(*_):
    raise Failed("check-failed")


class TogetherTests(unittest.TestCase):
    def test_every_solution_is_given_once_each_unknown_beside_its_own(self):
        self.assertEqual(found([eq(CIRCLE, 5), eq(XY, 2)]), ["-2, -1", "-1, -2", "1, 2", "2, 1"])
        self.assertEqual(found([eq(CIRCLE, 25), eq(Y, total(X, 1))]), ["-4, -3", "3, 4"])
        self.assertEqual(found([eq(total(X, Y), 10), eq(XY, 21)]), ["3, 7", "7, 3"])
        self.assertEqual(found([eq(total(X, Y), 10), eq(XY, 21)], "yx"), ["3, 7", "7, 3"])
        self.assertEqual(found([eq(total(X, Y, Z), 6), eq(total(XY, '["mul","y","z"]', '["mul","z","x"]'), 11),
                                eq('["mul","x","y","z"]', 6)], "xyz"),
                         ["1, 2, 3", "1, 3, 2", "2, 1, 3", "2, 3, 1", "3, 1, 2", "3, 2, 1"])

    def test_a_large_prime_may_be_typed(self):
        prime = 2 ** 61 - 1
        rows = [eq(total(power(X, 2), by(prime, Y)), 1), eq(total(power(Y, 2), by(prime, X)), 3)]
        self.assertEqual(len(found(rows)), 4)

    def test_one_that_is_a_solution_several_times_over_is_given_once(self):
        self.assertEqual(found([eq(CIRCLE, 2), eq(total(X, Y), 2)]), ["1, 1"])
        self.assertEqual(found([eq(power(X, 3), 0), eq(power(total(X, Y), 2), 0)]), ["0, 0"])

    def test_those_that_are_not_real_are_after_those_that_are(self):
        self.assertEqual(found([eq(power(X, 3), 1), eq(Y, power(X, 2))])[0], "1, 1")
        self.assertEqual(found([eq(power(X, 2), -1), eq(Y, X)]), ["(-1·i), (-1·i)", "i, i"])

    def test_solutions_close_together_are_told_apart(self):
        # (x − 1)(x − 1 − 10⁻²⁰) = 0.
        far = 10 ** 20
        near = total(by(far, power(X, 2)), by(-2 * far - 1, X), far + 1)
        # The other is a fraction too long to read, and has a decimal.
        long = "decimal(100000000000000000001000000000, 29)"
        self.assertEqual(found([eq(near, 0), eq(Y, X)]), ["1, 1", "%s, %s" % (long, long)])

    def test_solutions_no_decimal_of_30_digits_tells_apart_are_not_given_as_one(self):
        # x is √2, and √2 and 10⁻⁴⁰ more.
        near = total(X, by(-1, over(1, 10 ** 40)))
        rows = [eq(by(total(power(X, 2), -2), total(power(near, 2), -2)), 0), eq(Y, X)]
        replied, = json.loads(bridge.reply(request(rows, "xy")))["cases"]
        lines = replied["forms"][0]["expression"][1:]
        self.assertEqual((len(lines), len({json.dumps(line) for line in lines})), (4, 4))

    def test_a_long_one_is_given_by_decimals_and_is_said_to_be(self):
        rows = [eq(total(power(X, 3), Y), 2), eq(total(power(Y, 3), X), 1)]
        reply, = json.loads(bridge.reply(request(rows, "xy")))["cases"]
        form, = reply["forms"]
        self.assertEqual((reply["checked"], form["approximate"], len(form["expression"]) - 1), ("numerically", True, 9))

    def test_a_writing_that_is_not_shown_to_be_a_root_gives_way_to_the_decimal(self):
        # 2(x² − z)² = 2z⁴ + 1 and (x² − z)² = −z²: y has a root in a root that is not shown to be one.
        inside = total(power(X, 2), by(-1, Z))
        rows = [eq(total(by(-2, power(inside, 2)), by(2, power(Z, 4))), -1), eq(power(inside, 2), by(-1, power(Z, 2))),
                eq(by(4, Y), total(by(5, power(inside, 2)), by(5, by(inside, power(Z, 2))), 6))]
        replied, = json.loads(bridge.reply(request(rows, "xyz")))["cases"]
        self.assertEqual((replied["checked"], replied["forms"][0]["approximate"]), ("numerically", True))
        rows = request([eq(CIRCLE, 4), eq(X, Y)], "xy")
        self.assertIn(b'"sqrt"', bridge.reply(rows))
        for shown in (lambda checks, whole, variable, root: checks.passed.append("numerically"), refused):
            with patch.attribute(check.Checks, "root", shown):
                self.assertIn(b'"approximate":true', bridge.reply(rows))

    def test_where_something_typed_divides_by_0_is_no_solution(self):
        self.assertEqual(found([eq(over(total(power(X, 2), by(-1, power(Y, 2))), total(X, by(-1, Y))), 3), eq(XY, 2)]),
                         ["1, 2", "2, 1"])
        self.assertEqual(found([eq(over(power(X, 2), X), Y), eq(power(Y, 2), Y)]), ["1, 1"])
        self.assertEqual(found([eq(over(XY, X), 0), eq(X, 0)]), "no-solution")
        self.assertEqual(found([eq(over(X, over(X, Y)), 0), eq(X, 1)]), "no-solution")
        self.assertEqual(found([eq(over(1, total(X, by(-1, X))), 0), eq(XY, 1)]), "not-defined")
        # A power of 0 is 1.
        self.assertEqual(found([eq(by(power(X, 0), power(Y, 2)), 1), eq(XY, 0)]), ["0, -1", "0, 1"])

    def test_that_there_is_no_solution_is_said(self):
        self.assertEqual(found([eq(CIRCLE, 1), eq(CIRCLE, 2)]), "no-solution")
        self.assertEqual(found([eq(XY, 1), eq(X, 0)]), "no-solution")

    def test_that_there_is_no_end_of_them_is_said_of_all_and_not_of_the_real_ones(self):
        self.assertEqual(found([eq(CIRCLE, 5), eq(by(2, CIRCLE), 10)]), NO_END)
        self.assertEqual(found([eq(XY, 0), eq(by(X, Z), 0)], "xyz"), NO_END)
        # One solution is real, x = y = 0, and y = ix are others.
        self.assertEqual(found([eq(CIRCLE, 0)]), NO_END)
        self.assertEqual(found([eq(CIRCLE, 0), eq(by(X, CIRCLE), 0)]), NO_END)

    def test_a_number_is_what_it_comes_to(self):
        root = '["sqrt",2]'
        self.assertEqual(found([eq('["mul",["sqrt",2],"x",["sqrt",2],"y"]', 4), eq(total(X, Y), '["add",["sqrt",4],1]')]),
                         ["1, 2", "2, 1"])
        self.assertEqual(found([eq(XY, '["decimal",15,1]'), eq(total(X, Y), '["decimal",25,1]')]), ["1, (3/2)", "(3/2), 1"])
        self.assertEqual(found([eq(by(root, power(X, 2)), 4), eq(XY, 1)]), "cannot-solve")

    def test_what_is_no_polynomial_or_has_a_letter_in_it_is_not_solved(self):
        for one in ('["sqrt","x"]', '["sin","x"]', '["pow",2,"x"]', '["mul","a","x"]', '["pow","x",["div",1,2]]', '["abs","y"]',
                    '["pow","x","y"]', '["pow","x","a"]'):
            with self.subTest(one):
                self.assertEqual(found([eq(XY, one), eq(total(X, Y), 3)]), "cannot-solve")
        self.assertEqual(found(['["ne","x",1]', eq(XY, 3)]), "cannot-solve")

    def test_what_is_past_the_bounds_is_said_to_be_too_large(self):
        self.assertEqual(found([eq(power(X, 101), 1), eq(XY, 1)]), "too-large")
        self.assertEqual(found([eq(power(X, 5), total(Y, 1)), eq(power(Y, 6), X)]), "too-large")
        self.assertEqual(found([eq(power(X, 18), 1), eq(power(Y, 18), 1)]), "too-large")
        self.assertEqual(found([eq(power(total(X, by(10 ** 70, Y)), 30), 1), eq(XY, 1)]), "too-large")
        names = "vwxyz"
        self.assertEqual(found([eq(power('"%s"' % one, 2), 1) for one in names], names), "too-large")

    def test_a_long_one_is_stopped_wherever_it_has_come_to(self):
        def full(shift):
            return total(*(by((3 * one * one + 5 * other + shift) % 17 - 8 or 1, by(power(X, one), power(Y, other)))
                           for one in range(6) for other in range(6 - one)))
        rows = [eq(full(1), 0), eq(full(6), 0)]
        self.assertEqual(len(found(rows)), 25)
        state.record()
        for after in (2_000, 50_000, 400_000):
            with self.subTest(after):
                self.assertTrue(stopped(request(rows, "xy"), after))
                state.restore()
                self.assertEqual(found([eq(CIRCLE, 5), eq(XY, 2)]), ["-2, -1", "-1, -2", "1, 2", "2, 1"])


class CountTests(unittest.TestCase):
    """The proof that there are so many solutions and no more."""

    def setUp(self):
        _, x, y = ring("x,y", sympy.ZZ, grevlex)
        self.equations = [x**2 + y**2 - 5, x * y - 2]

    def test_every_answer_is_held_to_the_equations(self):
        points = ideals.points(self.equations, 25)
        self.assertEqual((points.polynomial.degree(), len(points.values)), (4, 2))
        weights = [0, 1] if points.values[1] == sympy.Poly(ideals.U, ideals.U, domain="QQ") else [1, 0]
        ideals._hold(self.equations, points.polynomial, points.values, weights)
        first, second = points.values
        for faulty in ([first, second + 1], [second, first], [first, first]):
            self.assertEqual(failed(lambda values=faulty: ideals._hold(self.equations, points.polynomial, values, weights)),
                             "check-failed")
        for polynomial in (points.polynomial ** 2, points.polynomial * (points.polynomial + 1)):
            self.assertEqual(failed(lambda one=polynomial: ideals._hold(self.equations, one, points.values, weights)),
                             "check-failed")

    def test_what_an_unknowns_own_polynomial_is_adds_up(self):
        x, y = self.equations[0].ring.gens
        made = ideals._made_of
        # As though what x is at the solutions were the roots of another polynomial than that of its powers.
        with patch.attribute(ideals, "_made_of", lambda rows, wanted: [[times + 1 for times in one] for one in made(rows, wanted)]):
            self.assertEqual(failed(lambda: ideals.points([(x - 1) ** 2 * (x - 3), y - x], 25)), "check-failed")

    def test_no_end_is_said_only_where_every_two_come_to_nothing(self):
        x, y = self.equations[0].ring.gens
        with patch.attribute(ideals, "basis", lambda _: [x**2 + y**2 - 5]):
            self.assertEqual(failed(lambda: ideals.points(self.equations, 25)), "check-failed")
        with patch.attribute(ideals, "basis", lambda _: self.equations):
            self.assertEqual(failed(lambda: ideals.points(self.equations, 25)), "check-failed")

    def test_the_work_is_bounded(self):
        with patch.attribute(ideals, "MOST_WORK", 3):
            self.assertEqual(failed(lambda: ideals.points(self.equations, 25)), "too-large")
        with patch.attribute(ideals, "MOST_TABLES", 3):
            self.assertEqual(failed(lambda: ideals.points(self.equations, 25)), "too-large")
        self.assertEqual(failed(lambda: ideals.points(self.equations, 3)), "too-large")

    def test_a_solution_that_is_joined_wrongly_is_not_given(self):
        rows = request([eq(CIRCLE, 5), eq(XY, 2)], "xy")
        with patch.attribute(polynomials, "_at", lambda one, disc, scale: (disc[0] + 2 ** scale // 3, *disc[1:])):
            self.assertIn(b'"failed":"check-failed"', bridge.reply(rows))


if __name__ == "__main__":
    unittest.main()
