"""An answer in its cases (bridge/cases.py): what an operation gives as one case, which of the ways to say a thing is
the one, and that what is said in another leaves as a sentence and never as half an answer."""

import json
import unittest

import bridge
from bridge import cases, coding, remarks
from bridge.tests import patch, replies

A, B, X = map(coding.Name, "abx")
K = ["whole-number", 1]
K_PI = ["mul", K, ["constant", "pi"]]
# An equation of x alone, one with two letters, and no equation.
ALONE = "solve", ["eq", ["sin", X], 0], [X]
OF_LETTERS = "solve", ["eq", ["mul", B, X], ["integral", ["pow", "t", 2], "t", 0, A]], [X]
OTHER = "simplify", ["add", A, B], []


def one(asked, structure, remark=(), only_where=(), checked="symbolically"):
    return json.loads(cases.of_one(asked, [(structure, False)], checked, remark, only_where))


class CasesTests(unittest.TestCase):
    def test_a_family_says_in_its_solution_what_its_number_is(self):
        root = ["eq", X, 1]
        for remark, form, given in (
                ({remarks.WHOLE}, ["eq", X, K_PI], ["eq", X, K_PI]),
                ({remarks.WHOLE_BUT_ZERO}, ["eq", X, K_PI], ["where", ["eq", X, K_PI], ["ne", K, 0]]),
                ({remarks.WHOLE_BUT_ZERO}, ["list", root, ["eq", X, K_PI]],
                 ["list", root, ["where", ["eq", X, K_PI], ["ne", K, 0]]]),
                ({remarks.WHOLE}, ["list", root, ["eq", X, K_PI]], ["list", root, ["eq", X, K_PI]])):
            with self.subTest(form=form, remark=remark):
                found = one(ALONE, form, remark)
                self.assertEqual(found["cases"][0]["forms"][0]["expression"], given)
                self.assertNotIn("remarks", found["cases"][0])
                self.assertNotIn("others", found)

    def test_an_answer_that_turns_on_letters_is_not_said_to_be_all_there_is(self):
        root = ["eq", X, ["div", 1, A]]
        self.assertEqual(cases.letters(*OF_LETTERS), [B, A])
        found = one(OF_LETTERS, root)
        self.assertEqual((found["others"], "where" in found["cases"][0]), ("not-given", False))
        self.assertEqual(one(OF_LETTERS, root, (), [["ne", A, 0]])["others"], "not-given")
        # That one is none at some values of them is said by its remark, and names no letter.
        why = {remarks.NOT_WHERE_IT_DIVIDES_BY_ZERO}
        for only_where, where in (((), None), ([["gt", B, 0]], [["gt", "b", 0]]), ([B, A], [["some", "a", "b"]]),
                                  ([A], [["some", "a"]])):
            with self.subTest(only_where):
                found = one(OF_LETTERS, root, why, only_where)
                self.assertEqual((found["others"], found["cases"][0].get("where")), ("not-given", where))
                self.assertEqual(found["cases"][0]["remarks"], ["not-where-it-divides-by-zero"])
        with self.assertRaises(ValueError):
            cases.encoded(OF_LETTERS, [{"checked": "symbolically", "forms": [{"expression": root, "approximate": False}],
                                        "remarks": ["not-where-it-divides-by-zero"]}], is_whole=True)
        # With no letter there is none to say it of.
        found = one(ALONE, ["eq", X, 1], {remarks.NOT_WHERE_IT_DIVIDES_BY_ZERO})
        self.assertNotIn("others", found)
        self.assertNotIn("where", found["cases"][0])
        # Another operation's result is all there is, but where it holds for some values alone.
        self.assertNotIn("others", one(OTHER, A))
        self.assertEqual(one(OTHER, A, (), [["ne", B, 0]])["others"], "not-given")

    def test_the_names_an_answer_holds_for_only_some_values_of_are_said_beside_why(self):
        divided, asked = "not-where-it-divides-by-zero", ("solve", ["eq", ["mul", B, X], A], [X])
        answer = cases.of_one(asked, [(["eq", X, ["div", A, B]], False)], "symbolically", {divided}, [A])
        found = json.loads(answer)
        self.assertEqual(found["cases"][0]["where"], [["some", "a"]])
        self.assertEqual(found["cases"][0]["remarks"], [divided])
        # And a test that states a reply sees both.
        stated = json.loads(replies.said(coding.encoded_request(*asked), answer))
        self.assertEqual((stated["only-where"], stated["remarks"]), (["a"], [divided]))
        # An integral that can say no more than the names is not given, and no equation with it is solved.
        whole = ["add", ["pow", A, 4], ["mul", -2, ["pow", A, 3]], ["mul", 5, ["pow", A, 2]], ["mul", -3, A], 7]
        t = coding.Name("t")
        equation = ["eq", ["integral", ["div", 1, ["add", t, whole]], t, 0, 1], X]
        self.assertEqual(json.loads(bridge.reply(coding.encoded_request("solve", equation, [X])))["failed"], "check-failed")

    def test_what_is_to_hold_is_written_in_one_order_each_thing_once(self):
        root, pi = ["div", B, A], ["constant", "pi"]
        for given, written in (
                ([["ne", B, 0], ["ne", A, 0], ["ne", B, 0]], [["ne", A, 0], ["ne", B, 0]]),
                ([["ne", 0, B], ["lt", 0, ["add", A, 1]], ["gt", B, A]],
                 [["gt", B, A], ["gt", ["add", A, 1], 0], ["ne", B, 0]]),
                ([["le", A, 3], ["gt", A, 0]], [["le", ["lt", 0, A], 3]]),
                ([["ge", A, B], ["lt", A, pi], ["gt", A, 0]], [["lt", ["lt", 0, A], pi], ["ge", A, B]]),
                ([["lt", ["le", A, 0], B]], [["le", A, 0], ["gt", B, 0]]),
                ([["eq", pi, B], ["le", ["lt", 0, A], B]], [["eq", B, pi], ["le", ["lt", 0, A], B]]),
                # What takes working out is as it was given.
                ([["gt", ["mul", 2, A], 0], ["gt", A, 0]], [["gt", A, 0], ["gt", ["mul", 2, A], 0]]),
                ([["lt", B, A], ["gt", A, B]], [["gt", A, B], ["lt", B, A]])):
            with self.subTest(given):
                self.assertEqual(one(OTHER, root, (), given)["cases"][0]["where"], written)
                self.assertEqual(one(OTHER, root, (), written)["cases"][0]["where"], written)

    def test_a_solution_given_twice_is_written_once_and_an_eigenvalue_as_often_as_it_is_one(self):
        def written(asked, form, remark=()):
            return one(asked, form, remark)["cases"][0]["forms"][0]["expression"]

        first, second = ["eq", X, 1], ["eq", X, 2]
        self.assertEqual(written(ALONE, ["list", first, second, first]), ["list", first, second])
        self.assertEqual(written(ALONE, ["list", first, first]), first)
        family = ["eq", X, K_PI]
        self.assertEqual(written(ALONE, ["list", family, first, family], {remarks.WHOLE_BUT_ZERO}),
                         ["list", ["where", family, ["ne", K, 0]], first])
        self.assertEqual(written(("eigenvalues", ["matrix", [2, 1], [0, 2]], []), ["list", 2, 2]), ["list", 2, 2])

    def test_other_forms_are_all_there_are(self):
        asked = None, ["sqrt", 2], []
        case = {"checked": "no", "forms": [{"expression": ["sqrt", 2], "approximate": False}]}
        written = cases.encoded(asked, [case])
        self.assertEqual(cases.decoded(asked, written), ([case], True))
        with self.assertRaises(coding.Refused):
            cases.decoded(asked, written[:-1] + b',"others":"not-given"}')

    def test_how_many_solutions_there_are_is_an_answer_and_any_other_sentence_a_failure(self):
        def asked(equation):
            return bridge.reply(cases_request(equation))

        def cases_request(equation):
            return coding.encoded_request("solve", equation, [X])
        for equation, reply in (
                (["eq", X, ["add", X, 1]], b'{"version":6,"cases":[{"failed":"no-solution"}]}'),
                (["eq", ["add", X, A], ["add", X, A]], b'{"version":6,"cases":[{"failed":"every-number"}]}'),
                (["eq", X, ["div", 1, 0]], b'{"version":6,"cases":[{"failed":"not-defined"}]}')):
            with self.subTest(equation):
                self.assertEqual(asked(equation), reply)
        self.assertEqual(bridge.reply(coding.encoded_request("simplify", ["div", 1, 0], [])),
                         b'{"version":6,"failed":"not-defined"}')

    def test_what_solve_is_asked_for_is_names_each_once_or_a_matrix(self):
        self.assertEqual(cases.unknowns(X), ([X], None))
        self.assertEqual(cases.unknowns(["list", X, A]), ([X, A], None))
        self.assertEqual(cases.unknowns(["matrix-of", X, 2, 10]), ([X], (2, 10)))
        for argument in (1, ["list", X, X], ["list", X, 1], ["tuple", X, A], ["matrix-of", X, 0, 2],
                         ["matrix-of", X, 2, 11], ["matrix-of", 1, 2, 2], ["add", X, A]):
            with self.subTest(argument):
                self.assertIsNone(cases.unknowns(argument))
                self.assertEqual(bridge.reply(coding.encoded_request("solve", ["eq", X, 2], [argument])),
                                 coding.failure("arguments-do-not-fit"))
        # One matrix is an answer for a matrix of its size alone.
        matrix = ["matrix", [1, 2], [3, 4]]
        self.assertIn(b'["eq","x",["matrix",[1,2],[3,4]]]',
                      bridge.reply(coding.encoded_request("solve", ["eq", X, matrix], [["matrix-of", X, 2, 2]])))
        self.assertEqual(bridge.reply(coding.encoded_request("solve", ["eq", X, matrix], [["matrix-of", X, 2, 3]])),
                         coding.failure("shapes-do-not-fit"))

    def test_a_reply_that_says_a_thing_another_way_leaves_as_a_sentence(self):
        def given(form, remark=(), only_where=()):
            def work(operation, value, arguments, checks, typed=None):
                checks.remark, checks.only_where = frozenset(remark), only_where
                return [(bridge.write.Written(form), False)]
            with patch.attribute(bridge.operations, "work", work):
                return bridge.reply(coding.encoded_request("solve", ["eq", X, B], [X]))

        self.assertIn(b'"cases":', given(["eq", X, B]))
        for wrong in ((["eq", A, B],), (B,), (["eq", X, X],), (["eq", X, B], {"planted"}),
                      (["eq", X, B], {remarks.EVERY_EXCEPT, remarks.REAL_ONLY}), (["eq", X, B], (), [["ne", X, 0]]),
                      (["eq", X, B], (), [["ne", 1, 0]]), (["eq", X, B], (), [["ne", B, 0], B]),
                      (["eq", X, ["whole-number", 2]],), (["eq", X, ["constant", "whole-number"]],)):
            with self.subTest(wrong):
                self.assertEqual(given(*wrong), coding.failure("could-not-do-this"))

    def test_a_statement_is_held_to_the_bounds_of_a_structure(self):
        deep = A
        for _ in range(coding.MAXIMUM_DEPTH - 2):
            deep = ["abs", deep]
        one(OTHER, A, (), [["ne", deep, 0]])
        for wrong in ([["ne", ["abs", deep], 0]], [["ge", A, 1.5]], [["ge", A, True]], ["x1"], [["ge", "x1", 0]],
                      [["ge", A]], [["ne", A]], [[]], [None], [("ge", A, 0)]):
            with self.subTest(str(wrong)[:60]), self.assertRaises(ValueError):
                one(OTHER, A, (), wrong)

    def test_a_function_that_has_the_name_of_an_answers_head_is_a_function(self):
        for head, sides in (("free", 1), ("free", 2), ("where", 1), ("where", 3), ("ne", 2)):
            called = [head] + [A, B, A][:sides]
            with self.subTest(called):
                self.assertEqual(one(OTHER, called)["cases"][0]["forms"][0]["expression"], called)
                asked = coding.encoded_request("simplify", ["add", called, called], [])
                reply = json.loads(bridge.reply(asked))
                self.assertEqual(reply["cases"][0]["forms"][0]["expression"], ["mul", 2, called])
                if called == ["free", A]:
                    # In a solution it is a number left free, by no number.
                    with self.assertRaises(ValueError):
                        one(OF_LETTERS, ["eq", X, called])
                else:
                    one(OF_LETTERS, ["eq", X, called])

    def test_the_names_of_an_equation_are_in_the_order_they_first_appear_and_none_a_bound_one(self):
        t, n, i = map(coding.Name, "tni")
        for structure, names in (
                (["add", B, ["mul", A, B], X], [B, A, X]),
                (["sum", ["mul", i, A], i, 1, n], [A, n]), (["add", ["sum", ["mul", i, A], i, i, n], i], [A, i, n]),
                (["integral", ["mul", t, A], t], [t, A]), (["integral", ["mul", t, A], t, 0, B], [A, B]),
                (["limit", ["mul", t, A], t, B], [A, B]), (["matrix", [B, A], [1, X]], [B, A, X]),
                (["derivative", ["pow", X, B], X], [X, B]), (["constant", "pi"], []), (["decimal", 15, 1], [])):
            with self.subTest(structure):
                self.assertEqual(cases.free_names(structure), names)


if __name__ == "__main__":
    unittest.main()
