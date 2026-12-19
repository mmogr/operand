# `make ci` runs every check, in order. Each check below says what failure it
# exists for.

SWIFT_SOURCES := Package.swift Sources Tests App/Operand

.PHONY: bootstrap project fmt fmt-check lint build build-app test selftest ci

# The Homebrew tools the Makefile needs, from the Brewfile.
bootstrap:
	brew bundle install

# Writes App/Operand.xcodeproj from App/project.yml. The project is committed.
project:
	cd App && xcodegen generate --quiet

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

# For a compiler warning in the app target, which App/project.yml makes an
# error, and for an app target that does not build for the simulator. Its
# DerivedData is kept under .build, so a copy of the tree builds in a folder
# of its own.
build-app:
	xcodebuild build -project App/Operand.xcodeproj -scheme Operand -configuration Debug \
		-destination 'generic/platform=iOS Simulator' -derivedDataPath .build/xcode -quiet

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

ci: fmt-check lint build build-app test selftest
