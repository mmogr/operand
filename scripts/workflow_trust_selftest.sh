#!/bin/sh
# For a `make check-workflows` that passes a workflow through which a pull
# request or an issue could act with a token that can write, by the rules
# scripts/workflow_trust.py holds. Each plant is a workflow of its own in the
# fixture scripts/selftest_fixture.sh builds, or a change to a labelling one.
set -eu

selftest=workflow_trust_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

planted=.github/workflows/planted.yml
rule='check_workflows: \.github/workflows/'
p="${rule}planted\\.yml: "

# workflow <trigger> <permission> <step>: a workflow that keeps every other
# rule, whose one job has `contents: <permission>` and runs <step>.
workflow() {
	printf '%s\n' "name: Planted
on: $1
concurrency:
  group: \${{ github.workflow }}-\${{ github.ref == 'refs/heads/main' && github.sha || github.ref }}
  cancel-in-progress: \${{ github.ref != 'refs/heads/main' }}
permissions:
  contents: read
jobs:
  planted:
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    permissions:
      contents: $2
    steps:
$3"
}
# writer <permissions> [<job lines>]: a job on pull_request that keeps every
# rule but these, with the condition, the permissions given as indented
# lines, and <job lines> after them.
same="github.event.pull_request.user.login != 'dependabot[bot]' && github.event.pull_request.head.repo.full_name == github.repository"
writer() {
	printf '%s\n' "name: Planted
on: pull_request
concurrency:
  group: \${{ github.workflow }}-\${{ github.ref == 'refs/heads/main' && github.sha || github.ref }}
  cancel-in-progress: \${{ github.ref != 'refs/heads/main' }}
permissions:
  contents: read
jobs:
  planted:
    if: $same
    runs-on: ubuntu-24.04
    timeout-minutes: 5
$1${2:+
$2}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
        with:
          persist-credentials: false
      - run: python3 -I scripts/label_pull_request.py"
}
good='    permissions:
      contents: read
      pull-requests: write
      issues: write'
# refuse <expected> <what> <workflow>: expects make check-workflows to fail on
# <workflow>, planted, with a line naming it and matching <expected>.
refuse() {
	printf '%s\n' "$3" > "$fixture/$planted"
	judge check-workflows "$p$1" "$2"
}
checkout='      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
        with:
          persist-credentials: false'
# The plants are literal text, for the workflow to read.
# shellcheck disable=SC2016
{
	refuse "step 1 of job planted has an expression in its run:" \
		"an expression in a run:" \
		"$(workflow push read '      - run: echo "${{ github.ref_name }}"')"
	refuse "the workflow runs on pull_request_target, which GitHub's default event policy blocks" \
		"pull_request_target, in a read-only job that keeps every other rule" \
		"$(workflow pull_request_target read "$checkout
      - run: python3 -I scripts/label_pull_request.py")"
	refuse "step 1 of job planted checks out with .*'ref'" \
		"the pull request's head checked out by a job that can write, on pull_request" \
		"$(workflow pull_request write "$checkout
          ref: \${{ github.event.pull_request.head.sha }}")"
	refuse "step 1 of job planted checks out with .*'repository'" \
		"another repository checked out by a job that can write" \
		"$(workflow push write "$checkout
          repository: mmogr/planted")"
	refuse "step 1 of job planted checks out with None" \
		"a checkout that leaves the token in the folder" \
		"$(workflow push write '      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1')"
	refuse "step 1 of job planted runs 'gh pr checkout 1'" \
		"a pull request checked out by a command, on issues" \
		"$(workflow issues read '      - run: gh pr checkout 1')"
	refuse "step 1 of job planted runs 'python3 -I scripts/label_issue.py; git fetch'" \
		"a second command after a listed script" \
		"$(workflow push write '      - run: python3 -I scripts/label_issue.py; git fetch')"
	refuse "step 1 of job planted runs 'scripts/ci_verdict.sh'" \
		"a script of the repository that is not listed, in a job that can write" \
		"$(workflow push write '      - run: scripts/ci_verdict.sh')"
	refuse "step 1 of job planted runs 'echo planted'" \
		"a command in a read-only job on issues" \
		"$(workflow issues read '      - run: echo planted')"
	refuse "step 1 of job planted checks out with .*'ref'" \
		"a checkout named in capitals, of the pull request's commit" \
		"$(workflow pull_request write '      - uses: Actions/Checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
        with:
          persist-credentials: false
          ref: ${{ github.event.pull_request.head.sha }}')"
	refuse "step 1 of job planted uses \./\.github/actions/planted, not one of the actions" \
		"an action of the repository in a job that can write, on pull_request" \
		"$(workflow pull_request write '      - uses: ./.github/actions/planted')"
	refuse "step 2 of job planted runs 'make lint'" \
		"a command in a job that can write, on pull_request" \
		"$(workflow pull_request write "$checkout
      - run: make lint")"
	refuse "step 2 of job planted uses googleapis/planted@0123456789012345678901234567890123456789, not one" \
		"an action from elsewhere that is not listed, in a job that can write" \
		"$(workflow push write "$checkout
      - uses: googleapis/planted@0123456789012345678901234567890123456789")"
}

# An expression in a run: of an action of the repository, inside a quoted
# heredoc. The expression is literal text, for the action to hold.
mkdir -p "$fixture/.github/actions/planted"
# shellcheck disable=SC2016
printf '%s\n' 'name: Planted' 'description: Planted.' 'runs:' '  using: composite' '  steps:' \
	'    - shell: bash' '      run: |' "        cat <<'TITLE'" '        ${{ github.event.pull_request.title }}' '        TITLE' \
	> "$fixture/.github/actions/planted/action.yml"
judge check-workflows "${rule%workflows/}actions/planted/action\\.yml: step 1 of the action has an expression" "an expression in a heredoc in an action of the repository"
workflow push read '      - run: echo planted' | sed '/^    permissions:$/,/^      contents: read$/c\
    permissions: write-all
' > "$fixture/$planted"
sed -i '' 's/^on: push$/on: pull_request/' "$fixture/$planted"
judge check-workflows "${p}step 1 of job planted runs 'echo planted'" "permissions: write-all on a job that runs a command, on pull_request"

# A job that can write on pull_request: the permissions, secrets and keys
# that would reach beyond labelling, and the condition.
# The plants are literal text, for the workflow to read.
# shellcheck disable=SC2016
{
	refuse "job planted can write contents on pull_request" "contents: write on pull_request" \
		"$(writer '    permissions:
      contents: write
      pull-requests: write')"
	refuse "job planted can write id-token on pull_request" "id-token: write on pull_request" \
		"$(writer "$good
      id-token: write")"
	refuse "job planted can write actions on pull_request" "actions and packages write on pull_request" \
		"$(writer "$good
      actions: write
      packages: write")"
	refuse "job planted can write on pull_request with permissions 'write-all', not a mapping" "write-all on pull_request" \
		"$(writer '    permissions: write-all')"
	refuse "job planted asks for the permission planted, which GitHub does not name" "an unknown permission on pull_request" \
		"$(writer "$good
      planted: write")"
	refuse "job planted can write on pull_request and names a secret other than GITHUB_TOKEN" "a secret in env: on pull_request" \
		"$(writer "$good" '    env:
      GH_TOKEN: ${{ secrets.RELEASE_PAT }}')"
	refuse "job planted can write on pull_request and has environment:" "environment: on pull_request" \
		"$(writer "$good" '    environment: planted')"
	refuse "job planted can write on pull_request and has container:" "container: on pull_request" \
		"$(writer "$good" '    container: ubuntu:24.04')"
	refuse "job planted can write on pull_request and has services:" "services: on pull_request" \
		"$(writer "$good" '    services:
      planted:
        image: ubuntu:24.04')"
	writer "$good" | sed '/^    if: /d' > "$fixture/$planted"
	judge check-workflows "${p}job planted can write on pull_request without if: " "a job that writes on pull_request without the condition"
	writer "$good" | sed 's/^    if: .*/    if: github.event.pull_request.head.repo.full_name == github.repository/' > "$fixture/$planted"
	judge check-workflows "${p}job planted can write on pull_request without if: " "the condition without Dependabot's author"
}
# The plant is literal text, for the workflow to read.
# shellcheck disable=SC2016
passes check-workflows "the job's token named as secrets.GITHUB_TOKEN" $planted "$(writer "$good" '    env:
      GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}')"

# The labelling workflows are held to the same.
edit .github/workflows/label-pull-request.yml '^(          persist-credentials: false)$' '\1\n          ref: planted'
judge check-workflows "${rule}label-pull-request\\.yml: step 1 of job label checks out with" "another commit checked out by the pull request's labelling"
edit .github/workflows/label-issue.yml '^(        run: python3 -I scripts/label_issue\.py)$' '\1 \&\& make build'
judge check-workflows "${rule}label-issue\\.yml: step 2 of job label runs" "a build in the issue's labelling"

# What the rules leave alone.
passes check-workflows "a read-only checkout of another commit, and a command, on push" $planted \
	"$(workflow push read "$checkout
          ref: planted
      - run: echo planted")"
passes check-workflows "a job that writes and runs a listed script, on push" $planted \
	"$(workflow push write "$checkout
      - run: python3 -I scripts/label_issue.py")"
passes check-workflows "a job that writes pull requests and issues alone, under the condition, on pull_request" $planted "$(writer "$good")"

finish
