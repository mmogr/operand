"""The templates a request holds are worked out before its operation runs,
innermost first: what each gives, and the key each says when it gives no
value, so a template SymPy could not do is never given as an answer."""

import unittest

import bridge
from bridge import check, coding
from bridge.tests import patch
from bridge.tests.test_coding import request

INFINITY = '["constant","infinity"]'


def reply(expression, operation="simplify", arguments=""):
    return bridge.reply(request(expression, operation, arguments))


def exact(structure, decimal=None, checked="no"):
    forms = '{"expression":%s,"approximate":false}' % structure
    if decimal:
        forms += ',{"expression":["decimal",%s,%d],"approximate":true}' % decimal
    return ('{"version":2,"forms":[%s],"checked":"%s"}' % (forms, checked)).encode("utf-8")


class IntegralTests(unittest.TestCase):
    def test_a_definite_integral_over_an_infinite_range_has_its_value(self):
        self.assertEqual(reply('["integral",["exp",["mul",-1,["pow","x",2]]],"x",["mul",-1,%s],%s]'
                               % (INFINITY, INFINITY)),
                         exact('["sqrt",["constant","pi"]]', ("177245385090551602729816748334", 29)))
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
        self.assertEqual(reply('["integral",["pow","x","x"],"x",0,1]'), coding.failure("no-antiderivative"))

    def test_an_indefinite_integrals_antiderivative_is_checked_and_integrate_works_it_out_once(self):
        antiderivative = exact('["mul",["add","x",-1],["exp","x"]]', checked="symbolically")
        self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]'), antiderivative)
        self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]', "integrate", '"x"'), antiderivative)
        with patch.attribute(check.Checks, "zero", lambda *_: False):
            self.assertEqual(reply('["integral",["mul","x",["exp","x"]],"x"]'), coding.failure("check-failed"))

    def test_approximate_works_out_in_decimals_what_cannot_be_done_exactly_but_not_what_diverges(self):
        self.assertEqual(reply('["integral",["pow","x","x"],"x",0,1]', "approximate", "10"),
                         b'{"version":2,"forms":[{"expression":["decimal",783430510712134407059264386527,30],'
                         b'"approximate":true}],"checked":"no"}')
        self.assertEqual(reply('["integral",["div",1,"x"],"x",1,%s]' % INFINITY, "approximate", "10"),
                         coding.failure("does-not-converge"))


class LimitTests(unittest.TestCase):
    def test_a_limit_is_taken_from_both_sides(self):
        self.assertEqual(reply('["limit",["pow",["add",1,["div",1,"n"]],"n"],"n",%s]' % INFINITY, "limit"),
                         exact('["constant","e"]', ("271828182845904523536028747135", 29)))
        self.assertEqual(reply('["limit",["div",1,["pow","x",2]],"x",0]', "limit"), exact(INFINITY))

    def test_a_limit_whose_sides_disagree_or_that_has_no_value_does_not_exist(self):
        for expression in ('["limit",["div",["abs","x"],"x"],"x",0]', '["limit",["div",1,"x"],"x",0]',
                           '["limit",["sin",["div",1,"x"]],"x",0]', '["limit",["sin","x"],"x",%s]' % INFINITY):
            with self.subTest(expression):
                self.assertEqual(reply(expression, "limit"), coding.failure("limit-does-not-exist"))


class SumAndProductTests(unittest.TestCase):
    def test_an_infinite_sum_that_converges_has_its_value(self):
        self.assertEqual(reply('["sum",["div",1,["pow","k",2]],"k",1,%s]' % INFINITY, "sum"),
                         exact('["div",["pow",["constant","pi"],2],6]', ("164493406684822643647241516665", 29)))

    def test_a_sum_that_diverges_says_so_whether_sympy_works_it_out_or_not(self):
        for body in ('["div",1,"k"]', '["pow",-1,"k"]', '["div",["pow","k","k"],["factorial","k"]]'):
            with self.subTest(body):
                self.assertEqual(reply('["sum",%s,"k",1,%s]' % (body, INFINITY), "sum"),
                                 coding.failure("does-not-converge"))

    def test_a_product_sympy_leaves_undone_is_not_given_but_its_decimal_is(self):
        product = '["product",["add",1,["div",1,["pow","k",2]]],"k",1,%s]' % INFINITY
        self.assertEqual(reply(product, "product"), coding.failure("could-not-do-this"))
        self.assertEqual(reply(product, "approximate", "10"),
                         b'{"version":2,"forms":[{"expression":["decimal",367607791037497772069569749203,29],'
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
                         b'{"version":2,"forms":[{"expression":["list",["eq","x",-2],["eq","x",2]],'
                         b'"approximate":false}],"checked":"symbolically"}')


if __name__ == "__main__":
    unittest.main()
