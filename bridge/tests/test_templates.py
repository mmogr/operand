"""The templates a request holds are worked out before its operation runs,
innermost first: what each gives, and the key each says when it gives no
value, so a template SymPy could not do is never given as an answer."""

import json
import unittest

import sympy

import bridge
from bridge import check, coding
from bridge.tests import patch
from bridge.tests.test_coding import request
from bridge.tests.test_operations import Draws, value

INFINITY = '["constant","infinity"]'


def reply(expression, operation="simplify", arguments=""):
    return bridge.reply(request(expression, operation, arguments))


def exact(structure, checked="no"):
    forms = '{"expression":%s,"approximate":false}' % structure
    return ('{"version":5,"forms":[%s],"checked":"%s"}' % (forms, checked)).encode("utf-8")


class IntegralTests(unittest.TestCase):
    def test_a_definite_integral_over_an_infinite_range_has_its_value(self):
        self.assertEqual(reply('["integral",["exp",["mul",-1,["pow","x",2]]],"x",["mul",-1,%s],%s]'
                               % (INFINITY, INFINITY)),
                         exact('["sqrt",["constant","pi"]]'))
        self.assertEqual(reply('["integral",["div",1,["pow","x",2]],"x",1,%s]' % INFINITY), exact("1"))

    def test_an_improper_integral_that_diverges_says_so(self):
        for expression in ('["integral",["div",1,"x"],"x",1,%s]' % INFINITY, '["integral",["div",1,"x"],"x",-1,1]',
                           '["integral",["div",1,["pow","x",2]],"x",-1,1]',
                           '["integral",["sin","x"],"x",0,%s]' % INFINITY,
                           # A pole inside the range, rather than at an end.
                           '["integral",["div",1,["add","x",-1]],"x",0,2]',
                           '["integral",["tan","x"],"x",0,["constant","pi"]]'):
            with self.subTest(expression):
                self.assertEqual(reply(expression), coding.failure("does-not-converge"))

    def test_an_improper_integral_that_converges_at_a_pole_at_its_end_has_its_value(self):
        self.assertEqual(reply('["integral",["div",1,["sqrt","x"]],"x",0,1]'), exact("2"))
        self.assertEqual(reply('["integral",["ln","x"],"x",0,1]'), exact("-1"))

    def test_an_integral_with_no_antiderivative_says_so_and_never_comes_back_undone(self):
        self.assertEqual(reply('["integral",["pow","x","x"],"x"]'), coding.failure("no-antiderivative"))
        self.assertEqual(reply('["integral",["pow","x","x"],"x",0,"a"]'), coding.failure("no-antiderivative"))

    def test_an_indefinite_integrals_antiderivative_is_checked_and_integrate_works_it_out_once(self):
        antiderivative = exact('["mul",["add","x",-1],["exp","x"]]', checked="symbolically")
        self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]'), antiderivative)
        self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]', "integrate", '"x"'), antiderivative)
        with patch.attribute(check.Checks, "zero", lambda *_: False):
            self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]'), coding.failure("check-failed"))

    def test_each_integral_of_an_integral_is_worked_out(self):
        # SymPy makes one integral of the two, with the limits of both.
        for structure, gives in (
                ('["integral",["integral",["mul","x","y"],"x"],"y"]', '["div",["mul",["pow","x",2],["pow","y",2]],4]'),
                ('["integral",["integral","x","x"],"x"]', '["div",["pow","x",3],6]'),
                ('["integral",["integral",["cos","x"],"x"],"x"]', '["mul",-1,["cos","x"]]'),
                ('["integral",["integral",["root","x",3],"x"],"x"]', '["div",["mul",9,["pow","x",["div",7,3]]],28]'),
                ('["integral",["integral",["mul","x","y"],"x"],"y",0,1]', '["div",["pow","x",2],4]'),
                ('["integral",["integral",["mul","x","y"],"x",0,1],"y"]', '["div",["pow","y",2],4]'),
                ('["derivative",["integral",["integral",["mul","x","y"],"x"],"y"],"y"]',
                 '["div",["mul",["pow","x",2],"y"],2]')):
            with self.subTest(structure):
                self.assertEqual(reply(structure), exact(gives, checked="symbolically"))
        # The outer one of a root of a name is held to its line at points.
        self.assertEqual(reply('["integral",["integral",["root","x",3],"x"],"y",0,1]'),
                         exact('["div",["mul",3,["pow","x",["div",4,3]]],4]', checked="numerically"))
        self.assertEqual(reply('["integral",["integral",["mul","x","y"],"x",0,1],"y",0,1]'), exact('["div",1,4]'))
        self.assertEqual(reply('["integral",["integral","x","x",0,-3],"x",0,2]'), exact("9"))
        self.assertEqual(reply('["integral",["integral",["pow","x","x"],"x"],"y"]'), coding.failure("no-antiderivative"))
        inner = '["integral",["integral",["mul","x","y","z"],"x"],"y"]'
        self.assertEqual(reply(inner, "integrate", '"z"'),
                         exact('["div",["mul",["pow","x",2],["pow","y",2],["pow","z",2]],8]', checked="symbolically"))
        # By the variable of the outer one, integrate works out the two, and goes no further.
        self.assertEqual(reply('["integral",["integral",["mul","x","y"],"x"],"y"]', "integrate", '"y"'),
                         exact('["div",["mul",["pow","x",2],["pow","y",2]],4]', checked="symbolically"))

    def test_integrals_of_integrals_drawn_at_random_have_the_powers_and_the_numbers_worked_out_by_hand(self):
        draw = Draws(1510)
        for _ in range(60):
            times, powers = draw.choice(range(1, 6)), {name: draw.choice(range(4)) for name in "xy"}
            structure = ["mul", times, *(["pow", name, power] for name, power in powers.items())]
            truth = sympy.Integer(times)
            for _ in range(draw.choice((2, 2, 3))):
                name, end = draw.choice("xy"), draw.choice((None, None, 1, 2, -3))
                structure = ["integral", structure, name] + ([] if end is None else [0, end])
                powers[name] += 1
                truth /= powers[name]
                if end is not None:
                    truth, powers[name] = truth * end ** powers[name], 0
            answer = json.loads(reply(json.dumps(structure, separators=(",", ":"))))
            for x, y in ((2, 3), (-2, 3), (-1, -2)):
                with self.subTest(structure, x=x, y=y):
                    found = value(answer["forms"][0]["expression"], {"x": x, "y": y})
                    wanted = float(truth * x ** powers["x"] * y ** powers["y"])
                    self.assertAlmostEqual(abs(found - wanted) / max(1, abs(wanted)), 0, 9)

    def test_approximate_works_out_in_decimals_what_cannot_be_done_exactly_but_not_what_diverges(self):
        self.assertEqual(reply('["integral",["pow","x","x"],"x",0,1]', "approximate", "10"),
                         b'{"version":5,"forms":[{"expression":["decimal",783430510712134407059264386527,30],'
                         b'"approximate":true}],"checked":"no"}')
        self.assertEqual(reply('["integral",["div",1,"x"],"x",1,%s]' % INFINITY, "approximate", "10"),
                         coding.failure("does-not-converge"))


class LimitTests(unittest.TestCase):
    def test_a_limit_is_taken_from_both_sides(self):
        self.assertEqual(reply('["limit",["pow",["add",1,["div",1,"n"]],"n"],"n",%s]' % INFINITY, "limit"),
                         exact('["constant","e"]'))
        self.assertEqual(reply('["limit",["div",1,["pow","x",2]],"x",0]', "limit"), exact(INFINITY))

    def test_a_limit_whose_sides_disagree_or_that_has_no_value_does_not_exist(self):
        for expression in ('["limit",["div",["abs","x"],"x"],"x",0]', '["limit",["div",1,"x"],"x",0]',
                           '["limit",["sin",["div",1,"x"]],"x",0]', '["limit",["sin","x"],"x",%s]' % INFINITY):
            with self.subTest(expression):
                self.assertEqual(reply(expression, "limit"), coding.failure("limit-does-not-exist"))


class SumAndProductTests(unittest.TestCase):
    def test_an_infinite_sum_that_converges_has_its_value(self):
        self.assertEqual(reply('["sum",["div",1,["pow","k",2]],"k",1,%s]' % INFINITY, "sum"),
                         exact('["div",["pow",["constant","pi"],2],6]'))

    def test_a_sum_that_diverges_says_so_whether_sympy_works_it_out_or_not(self):
        for body in ('["div",1,"k"]', '["pow",-1,"k"]', '["div",["pow","k","k"],["factorial","k"]]'):
            with self.subTest(body):
                self.assertEqual(reply('["sum",%s,"k",1,%s]' % (body, INFINITY), "sum"),
                                 coding.failure("does-not-converge"))

    def test_a_product_sympy_leaves_undone_is_not_given_but_its_decimal_is(self):
        product = '["product",["add",1,["div",1,["pow","k",2]]],"k",1,%s]' % INFINITY
        self.assertEqual(reply(product, "product"), coding.failure("could-not-do-this"))
        self.assertEqual(reply(product, "approximate", "10"),
                         b'{"version":5,"forms":[{"expression":["decimal",367607791037497772069569749203,29],'
                         b'"approximate":true}],"checked":"no"}')


class SettlingTests(unittest.TestCase):
    def test_a_derivative_template_is_worked_out_and_differentiate_by_its_own_variable_works_it_out_once(self):
        self.assertEqual(reply('["derivative",["mul","x",["sin","x"]],"x"]'),
                         exact('["add",["mul","x",["cos","x"]],["sin","x"]]'))
        self.assertEqual(reply('["derivative",["pow","x",3],"x"]', "differentiate", '"x"'),
                         exact('["mul",3,["pow","x",2]]'))
        # By another variable, the derivative's value is differentiated.
        self.assertEqual(reply('["derivative",["mul",["pow","x",3],"y"],"x"]', "differentiate", '"y"'),
                         exact('["mul",3,["pow","x",2]]'))

    def test_templates_are_worked_out_innermost_first_and_inside_any_expression(self):
        self.assertEqual(reply('["integral",["sum",["pow","x","k"],"k",0,2],"x",0,1]'), exact('["div",11,6]'))
        self.assertEqual(reply('["add",1,["sum","k","k",1,3]]'), exact("7"))
        self.assertEqual(reply('["eq",["integral","t","t",0,"x"],2]', "solve", '"x"'),
                         b'{"version":5,"forms":[{"expression":["list",["eq","x",-2],["eq","x",2]],'
                         b'"approximate":false}],"checked":"symbolically"}')


if __name__ == "__main__":
    unittest.main()
