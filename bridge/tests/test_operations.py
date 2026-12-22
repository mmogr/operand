"""Partial fractions, series and substitute, past their worked examples:
what each gives, what each refuses, and the key each says it by."""

import unittest

import bridge
from bridge import coding
from bridge.tests.test_coding import request


def exact(structure):
    return ('{"version":1,"forms":[{"expression":%s,"approximate":false}],"checked":false}'
            % structure).encode("utf-8")


class PartialFractionsTests(unittest.TestCase):
    def fractions(self, expression, arguments='"x"'):
        return bridge.reply(request(expression, "partial-fractions", arguments))

    def test_a_quotient_of_polynomials_is_a_sum_of_quotients(self):
        self.assertEqual(self.fractions('["div",1,["add",["pow","x",2],-1]]'),
                         exact('["add",["div",-1,["add",["mul",2,"x"],2]],["div",1,["add",["mul",2,"x"],-2]]]'))
        # Another name is a parameter of the polynomials in the variable.
        self.assertEqual(self.fractions('["div",1,["add",["pow","x",2],["mul",-1,["pow","a",2]]]]'),
                         exact('["add",["div",-1,["mul",2,"a",["add","a","x"]]],'
                               '["div",1,["mul",2,"a",["add",["mul",-1,"a"],"x"]]]]'))
        # A denominator that does not factor over the rationals is kept.
        self.assertEqual(self.fractions('["div",["add","x",1],["add",["pow","x",2],1]]'),
                         exact('["div",["add","x",1],["add",["pow","x",2],1]]'))

    def test_anything_but_a_quotient_of_polynomials_in_the_variable_says_so(self):
        for expression in ('["div",["sqrt","x"],["add","x",1]]', '["div",["exp","x"],["add","x",1]]',
                           '["div",1,["add",["sqrt","x"],1]]'):
            with self.subTest(expression):
                self.assertEqual(self.fractions(expression), coding.failure("not-rational"))

    def test_a_variable_that_is_not_a_name_and_the_wrong_count_of_arguments_are_refused(self):
        quotient = '["div",1,["add",["pow","x",2],-1]]'
        for arguments in ("2", '["add","x",1]', "", '"x","y"'):
            with self.subTest(arguments):
                self.assertEqual(self.fractions(quotient, arguments), coding.failure("arguments-do-not-fit"))


class SeriesTests(unittest.TestCase):
    def series(self, expression, arguments='"x",6'):
        return bridge.reply(request(expression, "series", arguments))

    def test_a_series_about_zero_goes_up_to_the_order_and_has_no_remainder(self):
        self.assertEqual(self.series('["cos","x"]'),
                         exact('["add",["div",["mul",-1,["pow","x",6]],720],["div",["pow","x",4],24],'
                               '["div",["mul",-1,["pow","x",2]],2],1]'))
        self.assertEqual(self.series('["exp","x"]', '"x",2'),
                         exact('["add",["div",["pow","x",2],2],"x",1]'))
        # A polynomial past the order is cut there.
        self.assertEqual(self.series('["add",["pow","x",9],"x"]'), exact('"x"'))
        # Another name is a coefficient.
        self.assertEqual(self.series('["exp",["mul","a","x"]]', '"x",2'),
                         exact('["add",["div",["mul",["pow","a",2],["pow","x",2]],2],["mul","a","x"],1]'))

    def test_about_a_pole_the_series_is_a_laurent_series(self):
        self.assertEqual(self.series('["div",1,["sin","x"]]', '"x",3'),
                         exact('["add",["div",["mul",7,["pow","x",3]],360],["div","x",6],["div",1,"x"]]'))
        self.assertEqual(self.series('["div",1,"x"]'), exact('["div",1,"x"]'))

    def test_a_series_whose_two_sides_differ_says_so(self):
        # From the right of 0 alone, |x| and √(x²) would be x.
        for expression in ('["abs","x"]', '["sqrt",["pow","x",2]]', '["sqrt","x"]',
                           '["mul","x",["abs","x"]]'):
            with self.subTest(expression):
                self.assertEqual(self.series(expression), coding.failure("no-series"))
        self.assertEqual(self.series('["pow",["abs","x"],2]'), exact('["pow","x",2]'))

    def test_no_term_past_the_order_is_given_and_a_fractional_power_is_one_sided(self):
        # From the right alone, √(x + x²) to the third power would end in a
        # term in x^(7/2); its two sides differ.
        self.assertEqual(self.series('["sqrt",["add","x",["pow","x",2]]]', '"x",3'), coding.failure("no-series"))
        self.assertEqual(self.series('["div",1,["sin","x"]]', '"x",2'),
                         exact('["add",["div","x",6],["div",1,"x"]]'))

    def test_what_has_no_series_of_powers_about_zero_says_so(self):
        for expression in ('["ln","x"]', '["exp",["div",1,"x"]]', '["mul",["ln","x"],"x"]'):
            with self.subTest(expression):
                self.assertEqual(self.series(expression), coding.failure("no-series"))

    def test_an_order_out_of_range_a_variable_not_a_name_and_the_wrong_count_of_arguments_are_refused(self):
        for arguments in ('"x",0', '"x",101', '"x",-1', '"x",["div",1,2]', '"x","y"', "2,6", '"x"', "",
                          '"x",6,6'):
            with self.subTest(arguments):
                self.assertEqual(self.series('["exp","x"]', arguments), coding.failure("arguments-do-not-fit"))


class SubstituteTests(unittest.TestCase):
    def substituted(self, expression, arguments):
        return bridge.reply(request(expression, "substitute", arguments))

    def test_the_replacement_takes_the_variables_place_and_what_that_leaves_is_worked_out(self):
        self.assertEqual(self.substituted('["add",["pow","x",2],"y"]', '"x",["add","y",1]'),
                         exact('["add","y",["pow",["add","y",1],2]]'))
        self.assertEqual(self.substituted('["derivative",["pow","x",2],"x"]', '"x",2'), exact("4"))
        self.assertEqual(self.substituted('["sum","k","k",1,"n"]', '"n",3'), exact("6"))
        # A name not in the expression leaves it as it was.
        self.assertEqual(self.substituted('["add","x",1]', '"y",2'), exact('["add","x",1]'))

    def test_a_bound_variable_is_not_replaced(self):
        self.assertEqual(self.substituted('["sum",["mul","a","k"],"k",1,3]', '"k",5'),
                         exact('["mul",6,"a"]'))

    def test_a_replacement_that_leaves_no_value_or_work_undone_says_so(self):
        self.assertEqual(self.substituted('["div",1,"x"]', '"x",0'), coding.failure("not-defined"))
        self.assertEqual(self.substituted('["integral",["pow","x","x"],"x",0,"a"]', '"a",1'),
                         coding.failure("no-antiderivative"))

    def test_a_replacement_that_is_not_an_expression_and_the_wrong_count_of_arguments_are_refused(self):
        for arguments in ('"x",["eq","y",1]', '"x",["list",1,2]', '"x",["matrix",[1,2]]', '2,3',
                          '["add","x",1],3', '"x"', "", '"x",2,3'):
            with self.subTest(arguments):
                self.assertEqual(self.substituted('["add","x",1]', arguments), coding.failure("arguments-do-not-fit"))


if __name__ == "__main__":
    unittest.main()
