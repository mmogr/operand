#!/bin/sh
# For a workflow, an action or a Makefile that breaks a rule
# scripts/check_workflows.py holds, while `make check-workflows` passes, and for
# a `make lint` that does not run it. Each rule is broken once in the fixture
# scripts/selftest_fixture.sh builds, and `make check-workflows` must fail
# naming it; one is broken again through `make lint`.
set -eu

selftest=check_workflows_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

# The rules scripts/check_workflows.py holds, each broken once in the
# fixture's own workflow, action or Makefile.
ci=.github/workflows/ci.yml
action=.github/actions/toolchain/action.yml
rule='check_workflows: '
edit $ci '^permissions:\n  contents: read$' 'permissions: write-all'
judge check-workflows "$rule.*top-level permissions" "permissions: write-all"
edit $ci '^    runs-on: xcode-27$' '    runs-on: macos-latest'
judge check-workflows "$rule.*runs-on 'macos-latest'" "runs-on: macos-latest"
edit $ci '^    timeout-minutes: [0-9]+\n' ''
judge check-workflows "$rule.*has no timeout-minutes" "a job with no timeout-minutes"
edit $ci 'actions/checkout@[0-9a-f]{40}' 'actions/checkout@v7'
judge check-workflows "$rule.*actions/checkout@v7, which is not pinned" "actions/checkout@v7"
edit $ci '^  cancel-in-progress: .*$' '  cancel-in-progress: true'
judge check-workflows "$rule.*concurrency must be" "cancel-in-progress: true"
# shellcheck disable=SC2016
edit $ci '^  group: .*$' '  group: ${{ github.workflow }}-${{ github.ref == '"'refs/heads/main'"' && github.sha || github.ref }}'
judge check-workflows "$rule.*concurrency must be" "a group for each commit on main"
edit $ci '^  pull_request:$' '  pull_request:\n    branches: [main]'
judge check-workflows "$rule.*pull_request trigger has a filter" "a branch filter on pull_request"
edit $ci '^    timeout-minutes: ([0-9]+)$' '    timeout-minutes: \1\n    continue-on-error: true'
judge check-workflows "$rule.*job [a-z-]+ has continue-on-error" "continue-on-error on a job"
edit $ci '^(      - name: Run the tests)$' '\1\n        continue-on-error: true'
judge check-workflows "$rule.*step [0-9]+ of job test has continue-on-error" "continue-on-error on a step"
edit $ci '^(    name: Test)$' '\1\n    if: false'
judge check-workflows "$rule.*job test has a job-level if" "a job-level if: on a leg"
edit $ci '^      - uses: \./\.github/actions/toolchain\n' ''
judge check-workflows "$rule.*does not run \./\.github/actions/toolchain" "a job without the toolchain action"
edit $ci '^      - uses: actions/checkout@.*\n        with:\n          persist-credentials: false\n' ''
judge check-workflows "$rule.*does not check out the commit" "a job without the checkout"
edit $action '^    - name: .*\n      shell: bash\n      run: make toolchain\n' ''
judge check-workflows "$rule.*action\.yml: the toolchain action does not run" "the toolchain action without make toolchain"
edit $action '^    - name: .*\n      shell: bash\n      run: make bootstrap\n' ''
judge check-workflows "$rule.*action\.yml: the toolchain action does not run" "the toolchain action without make bootstrap"
# The edit is the literal text $1, for shellcheck to find unquoted.
# shellcheck disable=SC2016
edit $action '^      run: scripts/select_xcode\.sh$' '      run: echo $1 \&\& scripts/select_xcode.sh'
judge check-workflows "$rule.*action\.yml: step 1: .*SC2086" "an unquoted argument in the toolchain action"
edit Makefile '^ci: toolchain ' 'ci: '
judge check-workflows "$rule.*make toolchain is not the first leg" "make toolchain taken out of ci:"
edit $ci '^  test:\n(?:(?:    .*)?\n)*' ''
edit $ci '^      - test\n' ''
judge check-workflows "$rule.*make test, a leg of ci:, is run by 0 jobs" "the test job taken out with its need"
edit $ci '^    if: always\(\)\n' ''
judge check-workflows "$rule.*ci-success has no if: always\(\)" "CI Success without if: always()"
edit $ci '^      - test\n' ''
judge check-workflows "$rule.*ci-success does not need test" "test taken out of CI Success's needs"
edit $ci '^        run: make test$' '        run: make test || true'
judge check-workflows "$rule.*runs 'make test \|\| true', not make <target> alone" "a leg's failure swallowed by its shell"
edit $ci 'run: scripts/ci_verdict\.sh' 'run: "true"'
judge check-workflows "$rule.*does not run scripts/ci_verdict\.sh" "CI Success without the verdict"
edit $ci '^(        run: make test)$' '        if: false\n\1'
judge check-workflows "$rule.*step [0-9]+ of job test carries \['if'\]" "an if: on a leg's step"
edit $ci '^(      - uses: \./\.github/actions/toolchain)$' '\1\n        if: false'
judge check-workflows "$rule.*step 2 of job [a-z-]+ carries \['if'\]" "an if: on the toolchain step"
edit $ci '^(      - name: Every other job succeeded or was skipped)$' '\1\n        if: false'
judge check-workflows "$rule.*step [0-9]+ of job ci-success carries \['if'\]" "an if: on the verdict step"
edit $action '^(      run: make toolchain)$' '      if: false\n\1'
judge check-workflows "$rule.*action\.yml: step [0-9]+ carries \['if'\]" "an if: on a step of the toolchain action"
edit $ci '^(jobs:)$' 'env:\n  MAKEFLAGS: -n\n\1'
judge check-workflows "$rule.*the workflow carries \['env'\]" "MAKEFLAGS set for the workflow"
edit $ci '^(        run: make build)$' '        env:\n          MAKEFLAGS: -n\n\1'
judge check-workflows "$rule.*step [0-9]+ of job build carries \['env'\]" "MAKEFLAGS set on a leg's step"
edit $ci '^(        run: make build-app)$' '        env:\n          DEVELOPER_DIR: /Applications/Xcode.app/Contents/Developer\n\1'
judge check-workflows "$rule.*step [0-9]+ of job build-app carries \['env'\]" "DEVELOPER_DIR set on a leg's step"
edit $ci '^(          persist-credentials: false)$' '\1\n          ref: main'
judge check-workflows "$rule.*step 1 of job [a-z-]+ checks out with" "a checkout of main"
edit $ci '^  pull_request:\n' ''
judge check-workflows "$rule.*the workflow runs on .*, not exactly" "the pull_request trigger taken out"
edit $ci '^    branches: \[main\]$' '    branches: [main, release]'
judge check-workflows "$rule.*the workflow runs on .*, not exactly" "push on another branch"
for key in '  planted: # a comment' '  "planted":' '  planted :'; do
	printf '%s\n    runs-on: xcode-27\n' "$key" >> "$fixture/$ci"
	judge check-workflows "$rule.*ci-success does not need planted" "a job written as $key"
done
plant check-workflows "$rule.*cannot read" $ci '  planted: &anchor'
plant check-workflows "$rule.*cannot read '\? planted' as a key" $ci '  ? planted'

# The generated files: any step added to the action or to ci.yml, however
# harmless its keys, makes them differ from what the renderer writes.
# The plant is literal text, for the workflow or make to read.
# shellcheck disable=SC2016
edit $action '^(    - name: .*\n      shell: bash\n      run: make toolchain)$' '    - name: Planted\n      shell: bash\n      run: echo MAKEFLAGS=-n >> "$GITHUB_ENV"\n\1'
judge check-workflows "$rule\.github/actions/toolchain/action\.yml: differs" "a step in the action that writes MAKEFLAGS to GITHUB_ENV"
# The plant is literal text, for the workflow or make to read.
# shellcheck disable=SC2016
edit $ci '^(      - name: Run the tests)$' '      - name: Planted\n        run: echo MAKEFLAGS=-n >> "$GITHUB_ENV"\n\1'
judge check-workflows "$rule\.github/workflows/ci\.yml: differs" "a step in the Test job that writes MAKEFLAGS to GITHUB_ENV"
edit $ci '^(      - name: Build the package with warnings as errors)$' '      - name: Planted\n        run: printf "build:\\n\\ttrue\\n" > Makefile\n\1'
judge check-workflows "$rule\.github/workflows/ci\.yml: differs" "a step that writes a new Makefile"
edit $ci '^(      - name: Every other job succeeded or was skipped)$' '      - name: Planted\n        run: printf "exit 0\\n" > scripts/ci_verdict.sh\n\1'
judge check-workflows "$rule\.github/workflows/ci\.yml: differs" "a step in CI Success that overwrites the verdict"
edit $ci '^    name: Format$' '    name: CI Success'
judge check-workflows "$rule.*job format is named 'CI Success'" "Format renamed CI Success"

# The legs come from make's own database, however `ci` is written.
plant check-workflows "$rule.*no job in scripts/render_workflow.py for the legs \['extra'\]" Makefile '
extra:
	true
ci: extra'
plant check-workflows "$rule.*ci has a recipe, which no job runs" Makefile '
ci:
	@echo planted'
edit Makefile '^(\.PHONY: .*) ci$' '\1'
plant check-workflows "$rule.*ci is not phony" Makefile '
c%: extra
	@echo planted
extra:
	true'

# A rule that matches any goal, with a recipe make runs even under -q, must
# not run while the legs are read: each leaves no marker, whatever else
# `make check-workflows` says about the Makefile.
no_marker() {
	printf '%s\n' "$2" >> "$fixture/Makefile"
	make -C "$fixture" -s check-workflows > /dev/null 2>&1 || true
	if [ -e "$fixture/planted-marker" ]; then
		echo "$selftest: reading the legs ran the recipe of $1" >&2
		failed=1
	else
		echo "make check-workflows runs no recipe of $1"
	fi
	git -C "$fixture" reset -q --hard
	git -C "$fixture" clean -fdq
}
no_marker "a match-anything rule marked +" '
%:
	+touch planted-marker'
no_marker "a .DEFAULT rule marked +" '
.DEFAULT:
	+touch planted-marker'
# The plant is make's literal text, for make to read.
# shellcheck disable=SC2016
no_marker "a match-anything rule that calls \$(MAKE)" '
%:
	$(MAKE) -f /dev/null; touch planted-marker'

# The plant is make's literal text, for make to read.
# shellcheck disable=SC2016
plant check-workflows "$rule.*no job in scripts/render_workflow.py for the legs \['goal'\]" Makefile '
ifeq ($(MAKECMDGOALS),ci)
ci: goal
endif
goal:
	true'
printf 'ci: included\nincluded:\n\ttrue\n' > "$fixture/planted.mk"
plant check-workflows "$rule.*no job in scripts/render_workflow.py for the legs \['included'\]" Makefile 'include planted.mk'
# The plant is literal text, for the workflow or make to read.
# shellcheck disable=SC2016
edit Makefile '^ci: (.*)$' 'LEGS := variable\nci: \1 $(LEGS)'
judge check-workflows "$rule.*no job in scripts/render_workflow.py for the legs \['variable'\]" "a leg named through a variable"

# Every workflow, however its triggers and runners are written.
second=.github/workflows/planted.yml
plant check-workflows "$rule\.github/workflows/planted\.yml: concurrency must be" $second 'name: Planted
on: [push, pull_request]
permissions:
  contents: read
jobs:
  planted:
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - run: "true"'
plant check-workflows "$rule.*job planted runs-on \['xcode-27'\]" $second 'on: workflow_dispatch
permissions:
  contents: read
jobs:
  planted:
    runs-on: [xcode-27]
    timeout-minutes: 5
    steps:
      - run: "true"'
plant check-workflows "$rule.*job planted is named 'CI Success'" $second 'on: workflow_dispatch
permissions:
  contents: read
jobs:
  planted:
    name: CI Success
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - run: "true"'
# The plant is literal text, for the workflow or make to read.
# shellcheck disable=SC2016
plant check-workflows "$rule.*job planted has a name that is not plain text" $second 'on: workflow_dispatch
permissions:
  contents: read
jobs:
  planted:
    name: ${{ github.workflow }}
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - run: "true"'
plant check-workflows "$rule\.github/workflows/planted\.yml: concurrency must be" $second 'name: Planted
on:
  - push # see: |
  - pull_request # see: |
permissions:
  contents: read
jobs:
  planted:
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - run: echo planted'
plant check-workflows "$rule.*step 1 of job planted has continue-on-error" $second 'name: Planted
on: workflow_dispatch
permissions:
  contents: read
jobs:
  planted:
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - # see: |
          uses: actions/checkout@v7
          continue-on-error: true'
plant check-workflows "$rule.*planted\.yml: job planted runs-on 'xcode-27', which is not one of the named images \['ubuntu-24\.04'\]" $second 'on: workflow_dispatch
permissions:
  contents: read
jobs:
  planted:
    runs-on: xcode-27
    timeout-minutes: 5
    steps:
      - run: "true"'
# ci.yml rendered for another image, as `make workflow` would write it.
edit scripts/render_workflow.py '^IMAGE = "xcode-27"$' 'IMAGE = "ubuntu-24.04"'
make -C "$fixture" -s workflow
judge check-workflows "$rule.*ci\.yml: job format runs-on 'ubuntu-24\.04', which is not one of the named images \['xcode-27'\]" "ci.yml rendered for ubuntu-24.04"
# CI Success rendered for the image the builds queue for, and with their
# toolchain, which it has no use for.
edit scripts/render_workflow.py '^VERDICT_IMAGE = "ubuntu-24\.04"$' 'VERDICT_IMAGE = "xcode-27"'
make -C "$fixture" -s workflow
judge check-workflows "$rule.*ci\.yml: job ci-success runs-on 'xcode-27', which is not one of the named images \['ubuntu-24\.04'\]" "CI Success rendered for xcode-27"
edit $ci '^(      - name: Every other job succeeded or was skipped)$' '      - uses: ./.github/actions/toolchain\n\1'
judge check-workflows "$rule.*step 2 of job ci-success carries \['uses'\]" "the toolchain action in CI Success"
printf 'on: push\nname: \377\n' > "$fixture/$second"
judge check-workflows "$rule\.github/workflows/planted\.yml: not UTF-8" "a workflow that is not UTF-8"

# Through make lint, which must run this check.
edit $ci '^permissions:\n  contents: read$' 'permissions: write-all'
judge lint "$rule.*top-level permissions" "permissions: write-all"

finish
