# What is true today

What the app does, claim by claim. [spec.md](spec.md) says what it is to
do, and a sentence moves from there to here in the change that makes it
true.

Each item of a list on this page is a claim. It ends in a marker, a comment
the rendered page does not show, that names what keeps it true. The marker
`<!-- test: Target.function -->` names a test: the function `@Test` marks, in
a file under `Tests/Target`, which `make test` runs. The marker
`<!-- gate: scripts/check_name.sh -->` names a check that `make enforce` runs.
`make check-claims` fails on a claim with no marker, and on a marker, here or
in the README, that names a test that does not exist or a check that
`make enforce` does not run.

## The package

- The package builds, and its one test passes.
  <!-- test: ExpressionCoreTests.theModuleBuildsAndLinks -->
