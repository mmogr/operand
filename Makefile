# `make ci` runs every check, in order. Each check below says what failure it
# exists for.

SWIFT_SOURCES := Package.swift Sources Tests

.PHONY: bootstrap fmt fmt-check lint build test selftest ci

# The Homebrew tools the checks need, from the Brewfile.
bootstrap:
	brew bundle install

fmt:
	swift format format --in-place --recursive $(SWIFT_SOURCES)

# For a Swift file that is not as swift-format writes it, so a diff holds only
# the change and never a reflow of what was there.
fmt-check:
	swift format lint --strict --recursive $(SWIFT_SOURCES)

# For a SwiftLint rule broken in Sources or Tests. --strict makes a warning
# fail as an error does.
lint:
	swiftlint lint --strict --quiet

# For a compiler warning in a library target, which Package.swift makes an
# error. The test targets compile in `make test`.
build:
	swift build

# For a test that fails, and for a compiler warning in a test target.
test:
	swift test

# For a check that passes what it exists to refuse. Every scripts/*_selftest.sh
# plants violations and fails unless each check refuses its plant, printing a
# line for each. A self-test that prints nothing planted nothing, and a run
# that finds no self-test has checked nothing; both fail.
selftest:
	@found=0; \
	for t in scripts/*_selftest.sh; do \
		[ -e "$$t" ] || continue; \
		found=1; \
		echo "== $$t"; \
		out=$$("$$t") || { printf '%s\n' "$$out"; exit 1; }; \
		[ -n "$$out" ] || { echo "selftest: $$t printed nothing, so it planted nothing" >&2; exit 1; }; \
		printf '%s\n' "$$out"; \
	done; \
	[ "$$found" = 1 ] || { echo 'selftest: no scripts/*_selftest.sh, so no check was tested' >&2; exit 1; }

ci: fmt-check lint build test selftest
