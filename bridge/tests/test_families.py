"""Solve gives the families of real solutions of an equation that has no end
of them, each member shown to solve it as typed, and says cannot-solve
rather than give a family it cannot hold to that."""

import json
import sys
import unittest

import sympy

from bridge import build, coding, families, members, scan, state, zeros
from bridge.tests import patch, probe, replies
from bridge.tests.test_coding import request
from bridge.tests.test_operations import Draws

PI = '["constant","pi"]'
K = '["constant","whole-number"]'
HALF = '["div",1,2]'
E = '["constant","e"]'
# How many equations `make test-bridge` draws for the probe, and the shapes
# it draws them from: those with one wave, which SymPy solves in a second or
# so. Among the others, a sum or a quotient of two waves, are equations it
# works on for minutes, and nothing here can stop it.
PROBED = 40
QUICK = (0, 1, 3, 5, 9, 10, 11, 13)


def solve(equation, variable='"x"'):
    return replies.reply(request(equation, "solve", variable))


def given(*items, remarks=("any-whole-number",), checked="symbolically", variable='"x"'):
    """The reply that lists `items`, each what the variable equals."""
    listed = ['["eq",%s,%s]' % (variable, item) for item in items]
    form = listed[0] if len(listed) == 1 else '["list",%s]' % ",".join(listed)
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"%s","remarks":%s}'
            % (form, checked, json.dumps(remarks, separators=(",", ":")))).encode("utf-8")


def eq(left, right="0"):
    return '["eq",%s,%s]' % (left, right)


def of(function, inside='"x"'):
    return '["%s",%s]' % (function, inside)


def over(top, bottom):
    return '["div",%s,%s]' % (top, bottom)


def times(*factors):
    return '["mul",%s]' % ",".join(factors)


def plus(*terms):
    return '["add",%s]' % ",".join(terms)


def power(base, exponent):
    return '["pow",%s,%s]' % (base, exponent)


def sets(*members):
    """What SymPy's real solver is made to give: a family for each member,
    an expression in n."""
    n = sympy.Dummy("n")
    return sympy.Union(*(sympy.ImageSet(sympy.Lambda(n, member(n)), sympy.S.Integers) for member in members))


class Stop(KeyboardInterrupt):
    """A cancel, as the interpreter's interrupt raises it."""


def stopped_in_the_family_code(data, after):
    """Sends `data`, stopping the request after `after` lines of the family
    code's own Python, as an interrupt lands there; whether it stopped."""
    ours = tuple(module.__file__ for module in (families, members, zeros, scan))
    count = [0]

    def trace(frame, event, argument):
        if frame.f_code.co_filename not in ours:
            return None
        if event == "line":
            count[0] += 1
            if count[0] == after:
                raise Stop
        return trace
    sys.settrace(trace)
    try:
        replies.reply(data)
        return False
    except Stop:
        return True
    finally:
        sys.settrace(None)


REAL_ONLY = ("any-whole-number", "real-solutions-only")
EXCEPT_ZERO = ("any-whole-number-except-zero",)
K_PI = times(K, PI)
TWO_K_PI = times("2", K, PI)
HALF_PI = over(PI, "2")
HALF_K_PI = over(K_PI, "2")


class FamiliesTests(unittest.TestCase):
    def held(self, cases):
        for equation, reply in cases:
            with self.subTest(equation):
                self.assertEqual(solve(equation), reply)

    def test_a_family_is_an_offset_and_a_step_times_any_whole_number(self):
        self.held([
            (eq(of("sin")), given(K_PI)),
            (eq(of("cos")), given(plus(HALF_PI, K_PI))),
            (eq(of("sin"), HALF), given(plus(over(PI, "6"), TWO_K_PI), plus(over(times("5", PI), "6"), TWO_K_PI))),
            (eq(of("tan"), "1"), given(plus(over(PI, "4"), K_PI))),
            (eq(of("sin", times("2", '"x"'))), given(HALF_K_PI)),
            (eq(times("2", of("sin"), of("cos"))), given(HALF_K_PI)),
            (eq('["pow",%s,2]' % of("sin"), "1"), given(plus(HALF_PI, K_PI))),
            # An angle in degrees is its number times π/180.
            (eq(of("sin", '["degrees","x"]'), HALF),
             given(plus("30", times("360", K)), plus("150", times("360", K)))),
            (eq(of("sin", times(PI, '"x"'))), given(K)),
            (eq(of("sin", times("100", '"x"'))), given(over(K_PI, "100"))),
            (eq(of("tan", times("3", '"x"')), '["sqrt",3]'), given(plus(over(PI, "9"), over(K_PI, "3")))),
            (eq(of("sin"), over("1", "3")),
             given(plus(of("asin", over("1", "3")), TWO_K_PI),
                   plus(PI, times("-1", of("asin", over("1", "3"))), TWO_K_PI))),
            # sin x and cos x are from −1 to 1, where their inverses are real.
            (eq(of("asin", of("sin")), "1"), given(plus("1", TWO_K_PI), plus("-1", PI, TWO_K_PI), remarks=REAL_ONLY)),
            (eq(of("acos", of("cos")), "1"), given(plus("1", TWO_K_PI), plus("-1", times("2", PI), TWO_K_PI), remarks=REAL_ONLY)),
        ])

    def test_the_whole_number_is_a_constant_and_never_the_name_k(self):
        self.assertEqual(solve(eq(of("sin", '"k"')), '"k"'), given(K_PI, variable='"k"'))
        self.assertNotEqual(coding.Name("k"), K)

    def test_a_root_of_no_family_is_listed_before_the_families_and_one_in_a_family_is_not(self):
        self.held([
            (eq(times(plus('"x"', "-1"), of("sin"))), given("1", K_PI)),
            (eq(times(plus('["pow","x",2]', "-4"), of("sin"))), given("-2", "2", K_PI)),
            # 0 is the member at k = 0.
            (eq(times('"x"', of("sin"))), given(K_PI)),
            (eq(times('["pow",["constant","e"],"x"]', of("sin"))), given(K_PI)),
        ])

    def test_a_member_the_equation_has_no_value_at_is_left_out_and_the_answer_says_so(self):
        self.held([
            (eq(over(of("sin"), '"x"')), given(K_PI, remarks=EXCEPT_ZERO, checked="numerically")),
            (eq(over(of("sin", times("2", '"x"')), '"x"')),
             given(HALF_K_PI, remarks=EXCEPT_ZERO, checked="numerically")),
            # The member left out is the one at k = 0, wherever it is.
            (eq(over(of("sin"), plus('"x"', times("-1000", PI)))),
             given(plus(times("1000", PI), K_PI), remarks=EXCEPT_ZERO, checked="numerically")),
            # tan x has no value where cos x is 0, so no member is lost.
            (eq(times(of("tan"), of("cos"))), given(K_PI)),
            (eq(over(of("sin"), plus(of("sin"), times("-1", HALF)))), given(K_PI)),
        ])

    def test_an_exception_that_is_not_one_member_of_one_family_cannot_be_solved(self):
        self.held([(equation, coding.failure("cannot-solve")) for equation in (
            # Two members to leave out.
            eq(over(of("sin"), times('"x"', plus('"x"', times("-1", PI))))),
            # One to leave out, of three families.
            eq(over(times(of("sin"), plus(times("2", of("sin")), "-1")), '"x"')),
            # Every member SymPy gives is where tan x has no value.
            eq(over(of("sin"), of("tan"))),
            eq(over(of("sin"), of("sin")), "1"), eq(of("tan"), of("tan")),
        )])

    def test_what_is_no_family_of_a_real_offset_and_step_cannot_be_solved(self):
        self.held([(equation, coding.failure("cannot-solve")) for equation in (
            eq(of("sin", times('"a"', '"x"'))), eq(of("sin", '["pow","x",2]')), eq(of("sin"), over('"x"', "10")),
            eq(of("cos"), '"x"'), eq('["abs",%s]' % of("sin"), HALF), eq(plus('"x"', of("sin"))),
            eq('["pow",["constant","e"],["mul",["constant","i"],"x"]]', "1"),
        )])

    def test_an_equation_that_may_have_complex_solutions_says_only_the_real_ones_are_listed(self):
        quarter_pi = over(PI, "4")
        self.held([
            (eq(of("sin"), of("cos")), given(plus(quarter_pi, K_PI), remarks=REAL_ONLY)),
            (eq(plus(of("sin"), of("cos")), "1"), given(TWO_K_PI, plus(HALF_PI, TWO_K_PI), remarks=REAL_ONLY)),
            # x² + 1 is 0 at i and −i, and sin x is 2 off the real line.
            (eq(times(plus('["pow","x",2]', "1"), of("sin"))), given(K_PI, remarks=REAL_ONLY)),
            (eq(times(plus(of("sin"), "-2"), of("sin"))), given(K_PI, remarks=REAL_ONLY)),
        ])

    def test_what_solve_answered_before_it_answers_the_same(self):
        self.held([
            ('["eq",["pow",2,"x"],8]', b'{"version":6,"forms":[{"expression":["eq","x",3],"approximate":false}],'
             b'"checked":"symbolically","remarks":["real-solutions-only"]}'),
            ('["eq",["pow",["constant","e"],"x"],1]',
             b'{"version":6,"forms":[{"expression":["eq","x",0],"approximate":false}],'
             b'"checked":"symbolically","remarks":["real-solutions-only"]}'),
            (eq(of("cos"), "2"), coding.failure("no-real-solution")),
            (eq(over("1", of("sin"))), coding.failure("no-solution")),
        ])

    def test_a_family_sympy_gives_falsely_or_leaves_out_is_not_given(self):
        found = sympy.solveset
        pi = sympy.pi
        for equation, members in (
                # Members that do not solve it.
                (eq(of("sin")), [lambda n: n * pi / 2]),
                (eq(of("sin"), HALF), [lambda n: pi / 6 + n * pi]),
                # A family left out, and half of one.
                (eq(of("sin"), HALF), [lambda n: pi / 6 + 2 * n * pi]),
                (eq(of("sin")), [lambda n: 2 * n * pi]),
                (eq(of("sin", times("100", '"x"'))), [lambda n: n * pi / 50]),
                # Left out of an equation that does not repeat, in the grid's reach.
                (eq(times('"x"', of("sin"))), [lambda n: 2 * n * pi]),
                (eq(times('["pow",["constant","e"],"x"]', of("sin", times("40", '"x"')))), [lambda n: n * pi / 20]),
                # Members at which the equation has no value.
                (eq(times(of("tan"), of("cos"))), [lambda n: pi / 2 + n * pi]),
                # A member that is not real, and one whose step is not a number.
                (eq(of("sin")), [lambda n: n * pi + sympy.I]), (eq(of("sin")), [lambda n: n**2 * pi])):
            def wrong(asked, variable, domain):
                return sets(*members) if domain is sympy.S.Reals else found(asked, variable, domain)
            with self.subTest(equation=equation), patch.attribute(sympy, "solveset", wrong):
                self.assertEqual(solve(equation), coding.failure("cannot-solve"))

    def test_a_single_root_is_given_once_and_not_where_the_equation_divides_by_0(self):
        less_ln_4, less_twice_ln_2 = plus('"x"', times("-1", of("ln", "4"))), plus('"x"', times("-2", of("ln", "2")))
        nested = plus('"x"', times("-1", of("sqrt", plus("5", times("2", of("sqrt", "6"))))))
        parted = plus('"x"', times("-1", of("sqrt", "2")), times("-1", of("sqrt", "3")))
        self.held((
            (eq(over(times(of("sin"), less_ln_4), less_twice_ln_2)), given(K_PI)),
            (eq(over(times(of("sin"), less_ln_4), plus('"x"', "-2"))), given('["ln",4]', K_PI)),
            (eq(times(of("sin"), less_ln_4, less_twice_ln_2)), given(times("2", of("ln", "2")), K_PI)),
            (eq(times(of("sin"), nested, parted)), given(plus(of("sqrt", "2"), of("sqrt", "3")), K_PI)),
            # A member there is left out too: π, where that is divided by less π.
            (eq(over(of("sin"), plus(less_ln_4, times("2", of("ln", "2")), times("-1", PI)))),
             given(plus(PI, K_PI), remarks=EXCEPT_ZERO, checked="numerically"))))

    def test_classes_of_members_with_no_value_are_left_out_of_what_sympy_gives(self):
        found = sympy.solveset

        def with_poles(asked, variable, domain):
            return sets(lambda n: n * sympy.pi / 2) if domain is sympy.S.Reals else found(asked, variable, domain)
        with patch.attribute(sympy, "solveset", with_poles):
            # tan x · sin 2x is 0 at kπ/2 less where tan x has no value.
            self.assertEqual(solve(eq(times(of("tan"), of("sin", times("2", '"x"'))))), given(K_PI))

    def test_sec_csc_and_cot_are_undone_as_what_each_is_1_over(self):
        def said(left, right):
            return json.loads(solve(eq(left, right))).get("forms")
        draw = Draws(580)
        for _ in range(6):
            number = (2 + draw.below(9)) * draw.choice((1, -1))
            inside = plus(times(str(1 + draw.below(4)), '"x"'), str(draw.below(7) - 3))
            for kind, under in (("sec", "cos"), ("csc", "sin"), ("cot", "tan")):
                with self.subTest((kind, number, inside)):
                    found = said(of(kind, inside), str(number))
                    self.assertIsNotNone(found)
                    self.assertEqual(found, said(of(under, inside), over("1", str(number))))
        back = of("acos", over("1", "8"))
        turned = plus(times("-1", back), times("2", PI), TWO_K_PI)
        self.held([
            (eq(plus(power(of("sec"), "2"), times("-9", of("sec")), "8")),
             given(TWO_K_PI, plus(back, TWO_K_PI), turned, remarks=REAL_ONLY)),
            (eq(times("3", of("cot", plus(times("2", '"x"'), "1"))), "7"),
             given(plus(over("-1", "2"), over(of("atan", over("3", "7")), "2"), HALF_PI, HALF_K_PI))),
            # Inside another function too.
            (eq(power(E, of("sec")), "3"),
             given(plus(of("acos", over("1", of("ln", "3"))), TWO_K_PI),
                   plus(times("-1", of("acos", over("1", of("ln", "3")))), times("2", PI), TWO_K_PI), remarks=REAL_ONLY)),
            # cot is 0 where tan has no value, and those are kept, but where tan is there too.
            (eq(of("cot")), given(plus(HALF_PI, K_PI))),
            (eq(power(of("cot"), "2"), of("cot")), given(plus(over(PI, "4"), K_PI), plus(HALF_PI, K_PI))),
            (eq(times(of("cot"), of("tan", times("2", '"x"')))), given(plus(HALF_PI, K_PI))),
            (eq(times(of("cot"), of("tan"))), coding.failure("no-solution")),
            (eq(of("sec"), over("1", "2")), coding.failure("no-real-solution")),
            (eq(of("csc")), coding.failure("no-solution")),
            # Looked for over the real numbers, and shown of the complex ones too.
            (eq(times(power(E, '"x"'), of("sec"))), coding.failure("no-solution")),
        ])
        self.assertNotIn("remarks", json.loads(solve(eq(times('"x"', of("sec"))))))

    def test_a_single_root_sympy_gives_falsely_fails_its_check(self):
        found = sympy.solveset

        def wrong(asked, variable, domain):
            if domain is not sympy.S.Reals:
                return found(asked, variable, domain)
            return sympy.Union(sympy.FiniteSet(1, 2), sets(lambda n: n * sympy.pi))
        with patch.attribute(sympy, "solveset", wrong):
            self.assertEqual(solve(eq(times(plus('"x"', "-1"), of("sin")))), coding.failure("check-failed"))

    def test_families_evenly_spaced_are_one_and_one_inside_another_is_dropped(self):
        pi = sympy.pi
        for before, after in (
                ([(0, 2 * pi), (pi, 2 * pi)], [(0, pi)]),
                ([(pi / 2, 2 * pi), (3 * pi / 2, 2 * pi)], [(pi / 2, pi)]),
                ([(3 * pi / 2, 2 * pi), (0, 2 * pi), (pi, 2 * pi), (pi / 2, 2 * pi)], [(0, pi / 2)]),
                ([(0, pi), (0, 2 * pi)], [(0, pi)]), ([(0, pi), (0, pi)], [(0, pi)]),
                ([(pi / 3, 2 * pi), (pi, 2 * pi), (5 * pi / 3, 2 * pi), (0, 2 * pi)],
                 [(0, 2 * pi), (pi / 3, 2 * pi / 3)]),
                # Not evenly spaced, so not joined, and given least offset first.
                ([(5 * pi / 6, 2 * pi), (pi / 6, 2 * pi)], [(pi / 6, 2 * pi), (5 * pi / 6, 2 * pi)]),
                ([(0, pi), (0, sympy.sqrt(2) * pi)], [(0, pi), (0, sympy.sqrt(2) * pi)])):
            with self.subTest(before=before):
                self.assertEqual(families.joined([(sympy.Integer(0) + offset, step) for offset, step in before]),
                                 [(sympy.Integer(0) + offset, step) for offset, step in after])

    def test_an_offset_sympy_writes_with_an_inverse_function_is_a_multiple_of_pi_once_shown_to_be(self):
        eighth = over(PI, "8")
        self.held([
            # SymPy gives atan(√(2 − √2)/√(2 + √2)), which is π/8, and its like.
            (eq(of("sin", times("3", '"x"')), of("cos")),
             given(plus(eighth, HALF_K_PI), plus(over(PI, "4"), K_PI), remarks=REAL_ONLY, checked="numerically")),
            (eq(of("tan", times("3", '"x"')), of("cot")),
             given(plus(eighth, over(K_PI, "4")), remarks=REAL_ONLY, checked="numerically")),
            (eq(times(of("cos", plus(times("4", '"x"'), PI)), of("csc"))),
             given(plus(eighth, over(K_PI, "4")), remarks=REAL_ONLY)),
            (eq(of("tan"), plus('["sqrt",2]', "-1")), given(plus(eighth, K_PI))),
            # One that is no such multiple is left as it is.
            (eq(of("tan"), "2"), given(plus(of("atan", "2"), K_PI))),
        ])
        pi, root = sympy.pi, sympy.sqrt
        written = sympy.atan(root(2 - root(2)) / root(root(2) + 2))
        other = pi - sympy.atan(root(root(2) + 2) / root(2 - root(2)))
        self.assertEqual(families._plain(written), pi / 8)
        self.assertEqual(families._plain(other), 5 * pi / 8)
        self.assertEqual(families._plain(sympy.asin(sympy.Rational(1, 3))), sympy.asin(sympy.Rational(1, 3)))
        self.assertEqual(families._plain(3 * pi / 7), 3 * pi / 7)
        # Within 10⁻⁴⁹ of π/8, and not it: decimals alone show nothing.
        near = sympy.atan(sympy.Rational(41421356237309504880168872420969807856967187537694, 10**50))
        self.assertLess(abs(sympy.N(near - pi / 8, 60)), sympy.Rational(1, 10**45))
        self.assertEqual(families._plain(near), near)
        self.assertFalse(families._same(near, pi / 8))
        # SymPy does not simplify the difference to 0, so the two are the
        # same only once the offset is written as π/8.
        self.assertFalse(families._same(written + pi, pi / 8 + pi))
        self.assertTrue(families._same(families._plain(written) + pi, 9 * pi / 8))
        self.assertTrue(families._same(written, written))

    def test_families_not_shown_to_be_evenly_spaced_are_given_apart(self):
        def no_proof(*_):
            raise NotImplementedError
        with patch.attribute(sympy, "minimal_polynomial", no_proof):
            reply = solve(eq(of("sin", times("3", '"x"')), of("cos")))
        # Three families, two with the offsets SymPy wrote, and each still true.
        self.assertEqual(reply.count(b'"eq"'), 3)
        self.assertEqual(reply.count(b'"atan"'), 2)
        self.assertIn(b'"remarks":["any-whole-number","real-solutions-only"]', reply)
        asked = json.loads(eq(of("sin", times("3", '"x"')), of("cos")))
        with patch.attribute(sympy, "minimal_polynomial", no_proof):
            self.assertEqual(probe.judged(asked), ("family", [], [], False))

    def test_an_equation_whose_rates_are_in_no_whole_number_ratio_does_not_repeat_and_is_scanned_on_the_grid(self):
        x = sympy.Symbol("x")
        unlike = eq(times(of("sin"), of("sin", times('["sqrt",2]', '"x"'))))
        typed = build.as_typed(coding.structure(json.loads(unlike)))
        self.assertIsNone(families._turn(typed, x))
        like = build.as_typed(coding.structure(json.loads(eq(of("sin", times("3", '"x"')), of("cos")))))
        self.assertEqual(families._turn(like, x), 2 * sympy.pi)
        outside = build.as_typed(coding.structure(json.loads(eq(times('"x"', of("sin"))))))
        self.assertIsNone(families._turn(outside, x))
        self.assertEqual(solve(unlike), given(over(times(K, '["sqrt",2]', PI), "2"), K_PI))
        # A family left out of it is found on the grid.
        found = sympy.solveset
        for members_given in ([lambda n: n * sympy.pi], [lambda n: n * sympy.pi / sympy.sqrt(2)]):
            def short(asked, variable, domain):
                return sets(*members_given) if domain is sympy.S.Reals else found(asked, variable, domain)
            with self.subTest(members_given), patch.attribute(sympy, "solveset", short):
                self.assertEqual(solve(unlike), coding.failure("cannot-solve"))

    def test_a_cancel_inside_the_family_code_stops_it_and_leaves_every_answer_as_it_was(self):
        asked = [eq(of("sin")), eq(of("sin", times("3", '"x"')), of("cos")), eq(over(of("sin"), '"x"')),
                 eq(times(plus('"x"', "-1"), of("sin")))]
        before = [solve(equation) for equation in asked]
        landed = 0
        # The state is recorded for this test alone: a record left behind
        # would have a later restore undo what another test patches.
        with patch.attribute(state, "STATE", None):
            state.record()
            for equation in asked:
                for after in (1, 7, 60, 400, 3_000, 20_000):
                    with self.subTest(equation=equation, after=after):
                        if stopped_in_the_family_code(request(equation, "solve", '"x"'), after):
                            landed += 1
                            state.restore()
            self.assertGreater(landed, 16)
            self.assertEqual([solve(equation) for equation in asked], before)
        self.assertEqual([solve(equation) for equation in asked], before)
        self.assertEqual(before[0], given(K_PI))

    def test_a_family_has_no_other_form_and_keeps_its_order(self):
        for form in ('["eq","x",%s]' % plus(over(PI, "6"), TWO_K_PI),
                     '["list",["eq","x",1],["eq","x",%s]]' % HALF_K_PI):
            with self.subTest(form):
                asked = form.replace('["constant","whole-number"]', '["whole-number",1]')
                reply = replies.reply(('{"version":6,"forms":%s}' % asked).encode("utf-8"))
                self.assertEqual(reply, ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no",'
                                         '"remarks":["any-whole-number"]}'
                                         % form).encode("utf-8"))

    def test_the_probe_finds_no_false_and_no_missing_solution(self):
        counts, wrong = probe.run(PROBED, shapes=QUICK)
        self.assertEqual(wrong, [])
        self.assertEqual(sum(counts.values()), PROBED)
        # It is no proof when nearly every equation says cannot-solve.
        self.assertGreater(counts.get("family", 0), PROBED // 4)


if __name__ == "__main__":
    unittest.main()
