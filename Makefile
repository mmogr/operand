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

# For a compiler warning, which Package.swift makes an error in every target.
build:
	swift build

# For a test that fails.
test:
	swift test

# For a check that passes what it exists to refuse. Every scripts/*_selftest.sh
# plants a violation and fails unless the check refuses it. A run that finds
# no self-test refuses to pass, because it has checked nothing.
selftest:
	@found=0; \
	for t in scripts/*_selftest.sh; do \
		[ -e "$$t" ] || continue; \
		found=1; \
		echo "== $$t"; \
		"$$t" || exit 1; \
	done; \
	[ "$$found" = 1 ] || { echo 'selftest: no scripts/*_selftest.sh, so no check was tested' >&2; exit 1; }

ci: fmt-check lint build test selftest
