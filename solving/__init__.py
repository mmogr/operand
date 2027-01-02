"""How often solve refuses an equation of the class ADR 0012 gives, how
often it answers wrongly, and which saved answers a change to the engine
changes. It ships in no app.

`draws.py` composes equations of the class at random from its grammar, and
`forms.py` fills numbers into the forms people write; `ask.py`, the one file
that imports the bridge, asks for each; `judge.py` holds the reply to the
equation as it is typed, with mpmath alone (`values.py`, `pieces.py`,
`truth.py`); `same.py` says whether two replies are one answer; `report.py`
adds up. `run.py` is what the scripts start, in a process for each part, so
the judge never shares one with the engine. An equation and a reply are lines
of text to all of them (`text.py`).

Linear equations in several unknowns have parts of their own: `systems.py`
draws them, `ranks.py` judges the answers by the rank of the equations at
numbers put in for their letters, and `several.py` runs the parts and adds up.
Polynomial ones are drawn by `curves.py` and judged by `meets.py`, which counts
the solutions by resultants, looks for more by Newton's steps, and puts each into
the equations as typed. Those with no end of solutions are drawn by `wide.py`,
and the families they are answered with judged by `spread.py`. Equations with an
unknown matrix are drawn by `matrices.py`, and `tables.py` works each side out as
a matrix of numbers for `ranks.py` to judge.

`make measure-solve` prints the figures, and `make test-solve` runs the tests
of this folder and a short run; scripts/check_bridge.sh holds that no file but
`ask.py` imports the bridge, and none SymPy.
"""
