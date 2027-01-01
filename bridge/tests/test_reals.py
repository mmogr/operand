"""Solve over the real numbers, which it falls back to when SymPy gives no
finite list of roots over the complex numbers: what it lists, that it says
so, and what it leaves unsolved rather than list short."""

import unittest

import sympy

from bridge import coding, reals, scan
from bridge.tests import patch, replies
from bridge.tests.test_coding import request


def solve(equation):
    return replies.reply(request(equation, "solve", '"x"'))


def real(*roots, checked="symbolically", approximate="false"):
    """The reply that lists `roots` as the real solutions only."""
    items = ['["eq","x",%s]' % root for root in roots]
    listed = items[0] if len(items) == 1 else '["list",%s]' % ",".join(items)
    return ('{"version":6,"forms":[{"expression":%s,"approximate":%s}],"checked":"%s",'
            '"remarks":["real-solutions-only"]}' % (listed, approximate, checked)).encode("utf-8")


class RealsTests(unittest.TestCase):
    def held(self, cases):
        for equation, reply in cases:
            with self.subTest(equation):
                self.assertEqual(solve(equation), reply)

    def test_a_finite_list_over_the_real_numbers_is_given_and_says_it_is_that(self):
        self.held([
            ('["eq",["abs","x"],2]', real("-2", "2")),
            ('["eq",["abs",["add","x",-1]],3]', real("-2", "4")),
            ('["eq",["pow",2,"x"],8]', real("3")),
            ('["eq",["add",["abs","x"],["abs",["add","x",-1]]],3]', real("-1", "2")),
            ('["eq",["pow",["constant","e"],["pow","x",2]],["constant","e"]]', real("-1", "1")),
            # The root a power's logarithms give is written the shorter way.
            ('["eq",["pow",["div",1,2],"x"],8]', real("-3")),
            ('["eq",["pow",4,"x"],8]', real('["div",3,2]')),
            # Confirmed once written as powers of e.
            ('["eq",["pow",["div",3,2],"x"],3]', real('["div",["ln",3],["ln",["div",3,2]]]')),
            ('["eq",["sinh","x"],1]', real('["ln",["add",1,["sqrt",2]]]')),
        ])

    def test_a_list_over_the_complex_numbers_that_may_be_short_is_not_given_as_all_of_them(self):
        # SymPy gives each one root or two over the complex numbers, though
        # they have no end.
        self.held([
            ('["eq",["pow",["div",3,2],"x"],["div",9,4]]', real("2")),
            ('["eq",["pow",2,"x"],["pow",3,"x"]]', real("0")),
            ('["eq",["pow",["constant","e"],"x"],["pow",["constant","e"],["pow","x",2]]]', real("0", "1")),
        ])
        # With another name the real solver is not asked, and solve's own method (stands.py) undoes the
        # power on the real line, only where a is above 0.
        self.assertEqual(solve('["eq",["pow",["div",3,2],"x"],"a"]'),
                         real('["div",["ln","a"],["ln",["div",3,2]]]')[:-1] + b',"only-where":[["gt","a",0]]}')

    def test_a_power_to_a_name_may_have_roots_without_end_and_one_to_a_fraction_has_not(self):
        # Written as powers of e, xᵃ stays e^(a·ln x), with x in an exponent,
        # and x² and √x come back as they were. The second kind is answered
        # with nothing factored, and the answer is what factoring gave.
        x, a = sympy.symbols("x a")
        short = [x**a - 2, x**(a / 2) - 2, (x + 1)**a - a * sympy.cos(a), x + x**(a + 1), sympy.sqrt(x) * x**a - 3,
                 x**sympy.I - 2]
        whole = [x**2 - sympy.sin(a), sympy.sqrt(x) + x - 2, x**sympy.Rational(-2, 3) - a, (x - 1) * (x * a)**sympy.Rational(3, 2),
                 sympy.cbrt(x + a) * x**5 - sympy.exp(a)]
        for difference in short:
            self.assertTrue(reals.may_be_short(sympy.Eq(difference, 0, evaluate=False), x), difference)
        with patch.attribute(sympy, "factor", lambda *_, **__: self.fail("factored")):
            for difference in whole:
                self.assertFalse(reals.may_be_short(sympy.Eq(difference, 0, evaluate=False), x), difference)
        # A power to a number that is not a fraction is factored as it was.
        asked = []
        own = sympy.factor
        with patch.attribute(sympy, "factor", lambda value, *more, **options: asked.append(value) or own(value, *more, **options)):
            self.assertFalse(reals.may_be_short(sympy.Eq(x**sympy.sqrt(2), 2), x))
        self.assertTrue(asked)

    def test_a_list_over_the_complex_numbers_that_is_whole_has_no_remark(self):
        power = '["pow",["constant","e"],"x"]'
        for equation in (
                '["eq",["pow","x",3],1]', '["eq",["div",1,["add","x",-1]],"x"]', '["eq",["sqrt","x"],2]',
                '["eq",["add",["sqrt","x"],"x"],2]', '["eq",["root","x",3],-2]', '["eq",["ln",["pow","x",2]],2]',
                # A factor that is never 0 adds no root.
                '["eq",["mul","x",%s],0]' % power, '["eq",["div",["add",["pow","x",2],1],%s],0]' % power,
                '["eq",["add",%s,["mul","x",%s]],0]' % (power, power)):
            with self.subTest(equation):
                reply = solve(equation)
                self.assertIn(b'"forms"', reply)
                self.assertNotIn(b"remark", reply)
        self.assertEqual(solve('["eq",["pow",2,"x"],0]'), coding.failure("no-solution"))

    def test_each_root_is_checked_against_the_equation_as_typed(self):
        self.held([
            # As typed, neither has a value at 2, nor the second at 0, and nothing else makes it 0, real or not.
            ('["eq",["div",["mul",["abs","x"],["add","x",-2]],["add","x",-2]],2]', real("-2")),
            ('["eq",["div",["pow","x",2],["abs","x"]],0]', coding.failure("no-solution")),
        ])
        found = sympy.solveset

        def wrong(equation, variable, domain):
            return sympy.FiniteSet(3, 5) if domain is sympy.S.Reals else found(equation, variable, domain)
        with patch.attribute(sympy, "solveset", wrong), patch.routes_alone():
            self.assertEqual(solve('["eq",["pow",2,"x"],8]'), coding.failure("check-failed"))

    def test_a_list_sympy_leaves_a_real_root_out_of_cannot_be_solved(self):
        found = sympy.solveset
        for equation, short in (
                ('["eq",["pow",2,"x"],8]', []), ('["eq",["pow",["div",1,2],"x"],8]', []),
                ('["eq",["pow",["constant","e"],["pow","x",2]],["constant","e"]]', [1]),
                # The two sides touch and do not cross, at a point off the grid.
                ('["eq",["pow",["add",["mul",3,["pow",2,"x"]],-1],2],0]', [])):
            def left_out(asked, variable, domain):
                return sympy.FiniteSet(*short) if domain is sympy.S.Reals else found(asked, variable, domain)
            with self.subTest(equation=equation, short=short), patch.attribute(sympy, "solveset", left_out), \
                    patch.routes_alone():
                self.assertEqual(solve(equation), coding.failure("cannot-solve"))

    def test_an_absolute_value_is_the_methods_and_sympys_real_solver_is_not_asked_of_one(self):
        found = sympy.solveset

        def unasked(asked, variable, domain):
            self.assertFalse(domain is sympy.S.Reals and asked.has(sympy.Abs), asked)
            return found(asked, variable, domain)
        with patch.attribute(sympy, "solveset", unasked):
            self.held([
                ('["eq",["abs","x"],2]', real("-2", "2")), ('["eq",["abs","x"],["div",1,3]]', real('["div",-1,3]', '["div",1,3]')),
                ('["eq",["abs",["add",["mul",3,"x"],-1]],0]', real('["div",1,3]')),
                ('["eq",["pow",["add",["mul",3,["abs","x"]],-1],2],0]', real('["div",-1,3]', '["div",1,3]')),
                ('["eq",["abs",["add",["abs","x"],-1]],2]', real("-3", "3")),
                ('["eq",["add",["abs","x"],["abs",["add","x",-1]]],3]', real("-1", "2")),
            ])
        # With the method left out, the route over the real numbers refuses each.
        with patch.routes_alone():
            for equation in ('["eq",["abs","x"],2]', '["eq",["abs",["add",["abs","x"],-1]],2]'):
                self.assertEqual(solve(equation), coding.failure("cannot-solve"))
        # One that SymPy takes the absolute value out of as it builds it, the variable being real, is the real solver's.
        with patch.routes_alone():
            self.assertEqual(solve('["eq",["pow",2,["abs",["pow","x",2]]],16]'), real("-2", "2"))

    def test_where_no_absolute_value_is_what_it_is_to_be_the_answer_is_of_every_number(self):
        # An absolute value is never below 0 or off the real line, whatever is inside it.
        self.held([
            ('["eq",["pow",["add",["abs","x"],-1],7],-2]', coding.failure("no-solution")),
            ('["eq",["div","x",["abs","x"]],0]', coding.failure("no-solution")),
        ])
        reply = solve('["eq",["mul",["add","x",-1],["add",["abs","x"],1]],0]')
        self.assertEqual(reply, b'{"version":6,"forms":[{"expression":["eq","x",1],"approximate":false}],'
                                b'"checked":"symbolically"}')

    def test_what_the_real_solver_takes_for_real_the_method_does_too(self):
        # ln |u| is real wherever it has a value, so its absolute value is undone on the real line.
        inside = '["ln",["abs",["add","x",-2]]]'
        self.held([('["eq",["abs",%s],1]' % inside, real(
            '["add",2,["mul",-1,["constant","e"]]]', '["add",2,["div",-1,["constant","e"]]]',
            '["add",["exp",-1],2]', '["add",2,["constant","e"]]'))])
        self.assertEqual(solve('["eq",["abs",["add",["ln",["add",["pow","x",2],1]],-1]],2]').count(b'"eq"'), 2)
        # ln x is not real below 0, where |ln x − 1| = 4 has solutions too.
        self.assertEqual(solve('["eq",["abs",["add",["ln","x"],-1]],4]'), coding.failure("cannot-solve"))

    def test_an_absolute_value_that_is_to_be_0_is_of_what_comes_to_0(self):
        # What is inside comes to 0 only as far as its decimals go, and its size is no more told from 0 than that.
        self.held([
            ('["eq",["abs",["add",["pow","x",2],-15]],0]', real('["mul",-1,["sqrt",15]]', '["sqrt",15]')),
            ('["eq",["abs",["add",["abs",["add",["pow","x",2],-44]],-3]],0]', real(
                '["mul",-1,["sqrt",47]]', '["mul",-1,["sqrt",41]]', '["sqrt",41]', '["sqrt",47]')),
        ])
        reply = solve('["eq",["abs",["add",["ln",["abs",["add",["pow","x",3],-3]]],["div",3,10]]],0]')
        self.assertEqual(reply.count(b'"eq"'), 2)

    def test_absolute_values_of_a_number_times_one_thing_have_one_sign_between_them(self):
        def size(of):
            return '["abs",%s]' % of
        six = ",".join(map(size, ('["add",7,["mul",-1,"x"]]', '["div","x",-51]', '["add","x",-19]', '["div","x",-42]', '"x"',
                                  '["div","x",-5]')))
        self.held([('["eq",["add",%s],40]' % six, real('["div",-49980,11579]', '["div",235620,11579]')),
                   ('["eq",["add",%s],["div",31,4]]' % six, coding.failure("no-real-solution")),
                   ('["eq",["add",["abs","x"],["abs",["mul",-2,"x"]]],6]', real("-2", "2"))])

    def test_an_absolute_value_inside_another_is_undone_by_its_row(self):
        def size(of):
            return '["abs",%s]' % of

        def quotient(top, bottom):
            return '["div",%s,%s]' % (top, bottom)
        past = '["add","x",1]'
        self.held([('["eq",%s,%s]' % (left, right), real(*roots)) for left, right, *roots in (
            (size('["add",["abs","x"],-1]'), "2", "-3", "3"),
            (size('["add",%s,-2]' % size('["add",["abs","x"],-1]')), '["div",1,2]',
             *(quotient(top, 2) for top in ('-7', '-5', '5', '7'))),
            (size('["add",%s,-4]' % size(quotient("1", past))), "16", quotient("-21", 20), quotient("-19", 20)),
            (size('["add",["div",1,["abs",["add","x",-2]]],-2]'), "36", quotient(75, 38), quotient(77, 38)),
            (size('["add",%s,-1]' % size(quotient("2", '["add","x",-3]'))), "50", quotient(151, 51), quotient(155, 51)),
            (size('["add",%s,-1]' % size(quotient("1", '["add",["mul",2,"x"],-1]'))), "20",
             quotient(10, 21), quotient(11, 21)),
            (size('["add",%s,-1]' % size(quotient('"x"', '["add","x",-1]'))), "30", quotient(31, 32), quotient(31, 30)),
        )])
        reply = solve('["eq",["abs",["add",["abs",["add",["ln",["abs",["add","x",-1]]],6]],-1]],2]')
        self.assertEqual(reply.count(b'"eq"'), 4)
        # Five beside each other are each taken by its two signs, and more than the cases are taken of are not.
        five, six = (",".join(size('["add","x",%d]' % -number) for number in range(count)) for count in (5, 6))
        self.held([('["eq",["add",%s],20]' % five, real("-2", "6")),
                   ('["eq",["add",%s],5]' % five, coding.failure("no-real-solution")),
                   ('["eq",["add",%s],30]' % six, coding.failure("cannot-solve"))])

    def test_the_logarithm_to_10_is_looked_for_as_that(self):
        self.held([('["eq",["log",["abs","x"]],2]', real("-100", "100"))])
        reply = solve('["eq",["abs",["add",["abs",["add",["log",["add",["pow","x",2],10]],-1]],["div",-1,4]]],["div",1,2]]')
        self.assertEqual(reply.count(b'"eq"'), 2)

    def test_what_the_method_shows_is_not_asked_of_sympys_real_solver(self):
        def refused(*_):
            raise AssertionError("SymPy's real solver is asked, which did not end in 60 s for the first of these")
        cubic = '["add",["pow","x",3],["mul",-1,"x"],-1]'
        with patch.attribute(reals, "roots", refused):
            for equation in ('["eq",["ln",["add",2,["tanh",%s]]],["div",1,2]]' % cubic, '["eq",["tanh",%s],["div",-1,3]]' % cubic,
                             '["eq",["ln",["add",2,["tanh",["add",["pow","x",4],["mul",-1,"x"]]]]],["div",1,2]]'):
                with self.subTest(equation):
                    self.assertIn(b"real-solutions-only", solve(equation))

    def test_a_flat_stretch_is_not_searched_for_a_dip(self):
        # tanh 5x is 1 to a double past 4, and the foot of each of some 400 dips there was looked for in 70 steps.
        x, asked, tanh = sympy.Symbol("x"), [], scan.OF_A_DOUBLE[sympy.tanh]

        def counted(value):
            asked.append(value)
            return tanh(value)
        with patch.entry(scan.OF_A_DOUBLE, sympy.tanh, counted):
            self.assertFalse(scan.missed(sympy.Eq(sympy.acos(sympy.tanh(5 * x)), 2), x, [sympy.atanh(sympy.cos(2)) / 5]))
            self.assertLess(len(asked), 5000)
            self.assertTrue(scan.missed(sympy.Eq((sympy.tanh(5 * x) - sympy.Rational(1, 3)) ** 2, 0), x, []))

    def test_a_function_of_a_double_is_sympys(self):
        for kind, worked in scan.OF_A_DOUBLE.items():
            for point in (-800.0, -3.7, -0.6, 0.0, 0.3, 0.9, 1.4, 5.2, 800.0):
                wanted = kind(sympy.Float(point))
                with self.subTest(kind, point=point):
                    if not wanted.is_real:
                        self.assertRaises((ArithmeticError, ValueError), worked, point)
                    elif abs(float(wanted)) == scan.INFINITY:
                        self.assertEqual(worked(point), float(wanted))
                    else:
                        self.assertAlmostEqual(worked(point), float(wanted), delta=1e-13 * (1 + abs(float(wanted))))

    def test_the_scan_finds_a_root_beside_a_pole_on_its_grid(self):
        x = sympy.Symbol("x")
        for left, right in ((abs(abs(1 / (x + 1)) - 4), 16), (abs(1 / abs(x - 2) - 2), 36), (1 / abs(x - 3), 10**6),
                            (abs(abs(1 / (2 * x - 1)) - 1), 20), (abs(abs(sympy.log(abs(x - 1)) + 6) - 1), 2)):
            with self.subTest(left=left):
                self.assertTrue(scan.missed(sympy.Eq(left, right), x, []))
        self.assertFalse(scan.missed(sympy.Eq(1 / (x + 1), 0), x, []))
        with sympy.evaluate(False):
            typed = sympy.Eq(sympy.log(abs(x), 10), 2)
        self.assertFalse(scan.missed(typed, x, [-100, 100]))

    def test_a_quotient_that_is_never_0_has_no_solution(self):
        self.held([('["eq",%s]' % sides, coding.failure("no-solution")) for sides in (
            '["div",1,["sin","x"]],0', '["div",1,["cosh","x"]],0',
            '["div",1,["add",["pow",["constant","e"],"x"],1]],0', '["tanh","x"],1')])

    def test_a_root_that_makes_the_sides_the_same_high_root_is_checked_at_once(self):
        # SymPy takes minutes to simplify 2^(1/100) - 2^(1/100).
        self.held([('["eq",["pow",2,["pow","x",2]],["pow",2,["div",1,100]]]',
                    real('["div",-1,10]', '["div",1,10]'))])

    def test_a_pole_a_jump_and_a_side_that_nears_0_are_not_taken_as_roots(self):
        self.held([
            ('["eq",["add",["div",1,["abs","x"]],["div",1,["pow",["constant","e"],"x"]]],0]',
             coding.failure("no-real-solution")),
            ('["eq",["div",["abs","x"],"x"],["div",1,2]]', coding.failure("no-real-solution")),
            ('["eq",["add",["pow",2,"x"],["pow",4,"x"]],0]', coding.failure("no-real-solution")),
            ('["eq",["div",["abs","x"],["add","x",-1]],3]', real('["div",3,2]')),
        ])

    def test_an_equation_with_no_real_root_says_only_that(self):
        self.held([('["eq",%s]' % sides, coding.failure("no-real-solution")) for sides in (
            '["pow",["constant","e"],"x"],-1', '["pow",2,"x"],-8', '["tanh","x"],2',
            '["abs","x"],["mul",-1,["cosh","x"]]')])

    def test_one_with_no_end_of_real_roots_or_none_sympy_lists_cannot_be_solved(self):
        self.held([('["eq",%s]' % sides, coding.failure("cannot-solve")) for sides in (
            '["sin","x"],["div","x",10]', '["abs","x"],"x"', '["div",["abs","x"],"x"],1', '["cos","x"],"x"',
            '["pow","x","x"],4')])

    def test_one_with_a_part_that_may_not_be_real_is_not_listed_short(self):
        # SymPy's real solver gives |√x| = 2 the root 4 and not -4, eⁱˣ = 1
        # the root 0 alone, and 0ˣ = 0, true above 0, none. It gives
        # x^(2/3) = 4 none either, though ±8 are.
        self.held([('["eq",%s]' % sides, coding.failure("cannot-solve")) for sides in (
            '["abs",["sqrt","x"]],2', '["abs",["ln","x"]],["constant","pi"]',
            '["pow",["constant","e"],["mul",["constant","i"],"x"]],1', '["pow",0,"x"],0', '["pow",-2,"x"],["div",1,4]',
            '["pow",2,["mul",["sqrt","x"],["sqrt","x"]]],["div",1,8]')])
        # With a root of x in it the real solver is not asked, and solve's own method (stands.py) gives
        # every solution: both of x^(2/3) = 4, over the complex numbers, and the real ones of the others.
        self.assertEqual(solve('["eq",["abs","x"],"a"]'),
                         real('["mul",-1,"a"]', '"a"')[:-1] + b',"only-where":[["ge","a",0]]}')
        self.assertEqual(solve('["eq",["pow","x",["div",2,3]],4]'),
                         b'{"version":6,"forms":[{"expression":["list",["eq","x",-8],["eq","x",8]],'
                         b'"approximate":false}],"checked":"symbolically"}')
        self.held([('["eq",["pow",["abs","x"],["div",2,3]],4]', real("-8", "8")),
                   ('["eq",["root","x",3],["abs","x"]]', real("0", "1"))])

    def test_one_solved_over_the_complex_numbers_says_nothing_of_the_real_ones(self):
        for equation in ('["eq",["pow","x",2],4]', '["eq",["pow","x",2],-4]', '["eq",["ln","x"],2]'):
            with self.subTest(equation):
                self.assertNotIn(b"remark", solve(equation))
        self.assertEqual(solve('["eq",["abs","x"],-1]'), coding.failure("no-solution"))


if __name__ == "__main__":
    unittest.main()
