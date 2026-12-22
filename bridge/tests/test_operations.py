"""Partial fractions and substitute, past their worked examples: what each
gives, what each refuses, and the key each says it by."""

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
                         coding.failure("could-not-do-this"))

    def test_a_replacement_that_is_not_an_expression_and_the_wrong_count_of_arguments_are_refused(self):
        for arguments in ('"x",["eq","y",1]', '"x",["list",1,2]', '"x",["matrix",[1,2]]', '2,3',
                          '["add","x",1],3', '"x"', "", '"x",2,3'):
            with self.subTest(arguments):
                self.assertEqual(self.substituted('["add","x",1]', arguments), coding.failure("arguments-do-not-fit"))


if __name__ == "__main__":
    unittest.main()
