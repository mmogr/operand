#!/bin/sh
# For an engine trial that the app's project reaches, that carries the app's
# bundle identifier or one that cannot be read, that lets a compiler warning
# pass, or that builds without its interpreter installed, while `make
# check-trial` passes, and for a `make lint` that does not run it. Each plant
# changes the app's spec, its project, Package.swift, the trial's spec or
# project, or the Makefile in the fixture scripts/selftest_fixture.sh builds,
# and `make check-trial` must fail naming it. The app's own interpreter, from
# .build/python, is allowed by its one path alone, and only where it may be. Then a binary file git ignores,
# put in the app's project as Xcode does, and a word in the app's spec that
# holds "trial" inside it, must not fail scripts/check_trial.sh. No plant
# downloads anything.
set -eu

selftest=check_trial_selftest
# shellcheck source=scripts/selftest_fixture.sh
. "$(dirname "$0")/selftest_fixture.sh"

app_project=App/Operand.xcodeproj/project.pbxproj
project=Trial/EngineTrial.xcodeproj/project.pbxproj
reach='check_trial: '

# The app's project reaching the trial or its interpreter, in any case.
edit App/project.yml '^(    sources:\n      - path: Operand)$' '\1\n      - path: ../Trial/EngineTrial'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names trial" "the trial's sources in the app's spec"
edit App/project.yml '^(    sources:\n      - path: Operand)$' '\1\n      - path: ../trial/enginetrial'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names trial" "the trial's sources in lower case in the app's spec"
edit App/project.yml '^(    dependencies:)$' '\1\n      - framework: ../.build/engine/python/Python.xcframework'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names python\\.xcframework" "the interpreter's framework in the app's spec"
# The app embeds the interpreter from .build/python, by that one path, as a
# framework dependency in its spec and one file reference in its project.
passes check-trial "the app's interpreter named by its one path in its spec" App/project.yml '      - framework: ../.build/python/python/Python.xcframework'
edit App/project.yml '^(    dependencies:)$' '\1\n      - framework: ../.build/python/python/Python.xcframework/ios-arm64'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names python\\.xcframework" "a slice of the app's framework in its spec"
edit App/project.yml '^(    dependencies:)$' '\1\n      # Python.xcframework'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names python\\.xcframework" "the framework named in a comment in the app's spec"
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        FRAMEWORK_SEARCH_PATHS: ../.build/python/python/Python.xcframework'
judge check-trial "${reach}App/project\\.yml:[0-9]+ names python\\.xcframework" "the app's framework path as a search path in its spec"
edit $app_project '^(/\* Begin PBXFileReference section \*/)$' '\1\n\t\tD0D0D0D0D0D0D0D0D0D0D0D0 /* Python.xcframework */ = {isa = PBXFileReference; lastKnownFileType = wrapper.xcframework; name = Python.xcframework; path = ../.build/engine/python/Python.xcframework; sourceTree = "<group>"; };'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+ names (python\\.xcframework|\\.build/engine)" "a file reference to the trial's interpreter in the app's project"
edit $app_project '^(/\* Begin PBXFileReference section \*/)$' '\1\n\t\tD0D0D0D0D0D0D0D0D0D0D0D0 /* Python.xcframework */ = {isa = PBXFileReference; lastKnownFileType = wrapper.xcframework; name = Python.xcframework; path = ../.build/python/python/Python.xcframework; sourceTree = "<group>"; };\n\t\tD1D1D1D1D1D1D1D1D1D1D1D1 /* Python.xcframework */ = {isa = PBXFileReference; lastKnownFileType = wrapper.xcframework; name = Python.xcframework; path = ../.build/python/python/Python.xcframework; sourceTree = "<group>"; };'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj holds [0-9]+ file references to Python\\.xcframework" "two more file references to the app's framework in its project"
# Python linked by hand, another framework folder, a variable in the one
# path, a folder reference into .build, and a link into it.
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        OTHER_LDFLAGS: -framework Python'
judge check-trial "${reach}App/project\\.yml:[0-9]+ links Python itself" "Python linked by hand in the app's spec"
plant check-trial "${reach}Config/Version\\.xcconfig:[0-9]+ links Python itself" Config/Version.xcconfig 'OTHER_LDFLAGS = -lpython3.15'
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        FRAMEWORK_SEARCH_PATHS: /Library/Frameworks'
judge check-trial "${reach}App/project\\.yml:[0-9]+ links Python itself, or searches /Library/Frameworks" "the system's framework folder searched by the app"
# The plant is the literal text $(SRCROOT), a build setting.
# shellcheck disable=SC2016
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        FRAMEWORK_SEARCH_PATHS: $(SRCROOT)/../.build/python/python'
judge check-trial "${reach}App/project\\.yml:[0-9]+ writes a variable in a path that names \\.build" "the one path written with a variable"
edit $app_project '^(/\* Begin PBXFileReference section \*/)$' '\1\n\t\tD2D2D2D2D2D2D2D2D2D2D2D2 /* python */ = {isa = PBXFileReference; lastKnownFileType = folder; name = python; path = ../.build/python; sourceTree = "<group>"; };'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+ is a folder reference into \\.build" "a folder reference to the install in the app's project"
edit $app_project '^(\t\t\t\tPRODUCT_NAME = Operand;)$' '\1\n\t\t\t\tFRAMEWORK_SEARCH_PATHS = "\\"../.build/python\\"";'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+ names \\.build/python" "another folder of the install searched by the app's project"
ln -s ../.build/python "$fixture/App/planted"
git -C "$fixture" add App/planted
judge check-trial "${reach}App/planted is a symbolic link into \\.build" "a committed link into .build"
passes check-trial "the framework's folder as xcodegen writes it in the search path" $app_project '					"\"../.build/python/python\"",'
# The app's one file reference: used only to embed the framework in the
# app, which must, and never to link it in the app.
edit $app_project '^(\t\t)[0-9A-F]{24} /\* Python\.xcframework in Embed Frameworks \*/ = \{isa = PBXBuildFile; fileRef = ([0-9A-F]{24}) .*$' '\g<0>\n\1D3D3D3D3D3D3D3D3D3D3D3D3 /* Python.xcframework in Frameworks */ = {isa = PBXBuildFile; fileRef = \2 /* Python.xcframework */; };'
edit $app_project '^(\t\t\t\t[0-9A-F]{24} /\* AppUI in Frameworks \*/,)$' '\1\n\t\t\t\tD3D3D3D3D3D3D3D3D3D3D3D3 /* Python.xcframework in Frameworks */,'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj uses Python\\.xcframework in Operand's PBXFrameworksBuildPhase" "the framework linked in the app"
edit $app_project '^\t\t\t\t[0-9A-F]{24} /\* Python\.xcframework in Embed Frameworks \*/,\n' ''
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj does not embed Python\\.xcframework in the app" "the framework left out of the app's embed"
edit $app_project '^\t\t[0-9A-F]{24} /\* Python\.xcframework \*/ = \{isa = PBXFileReference;.*\n' ''
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj holds 0 file references to Python\\.xcframework" "no file reference to the framework"
# The app's framework search paths and linker flags, held to what they may
# hold however they are written.
edit $app_project '^(\t\t\t\tPRODUCT_NAME = Operand;)$' '\1\n\t\t\t\tFRAMEWORK_SEARCH_PATHS = "/opt/homebrew/Frameworks";'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+: FRAMEWORK_SEARCH_PATHS holds /opt/homebrew/Frameworks" "another framework folder searched by the app's project"
# The plant is the literal text $(E), a build setting.
# shellcheck disable=SC2016
edit $app_project '^(\t\t\t\tPRODUCT_NAME = Operand;)$' '\1\n\t\t\t\tOTHER_LDFLAGS = "-framework Py$(E)thon";'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+: OTHER_LDFLAGS holds -framework" "a framework linked by a name with a variable in it"
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        FRAMEWORK_SEARCH_PATHS:\n          - /opt/homebrew/Frameworks'
judge check-trial "${reach}App/project\\.yml:[0-9]+: FRAMEWORK_SEARCH_PATHS holds /opt/homebrew/Frameworks" "another framework folder in a list in the app's spec"
plant check-trial "${reach}Config/Version\\.xcconfig:[0-9]+: OTHER_LDFLAGS holds -F/opt/homebrew" Config/Version.xcconfig 'OTHER_LDFLAGS[sdk=iphoneos*] = -F/opt/homebrew'
xcrun python3 -I -c 'import re, sys
path = sys.argv[1]
text = open(path).read()
open(path, "w").write(re.sub(r"^ *PRODUCT_BUNDLE_IDENTIFIER: .*\n", "", text, flags=re.M))' "$fixture/App/project.yml"
judge check-trial "${reach}App/project\\.yml sets PRODUCT_BUNDLE_IDENTIFIER on 0 lines, not one or more" "no identifier in the app's spec"
edit $app_project '^(\t\t\t\tPRODUCT_NAME = Operand;)$' '\1\n\t\t\t\tFRAMEWORK_SEARCH_PATHS = ../.build/engine/python;'
judge check-trial "${reach}App/Operand\\.xcodeproj/project\\.pbxproj:[0-9]+ names \\.build/engine" "the engine folder searched by the app's project"
edit Package.swift '\.target\(name: "ExpressionCore", ' '.target(name: "ExpressionCore", path: "Trial/EngineTrial", '
judge check-trial "${reach}Package\\.swift:[0-9]+ names trial" "a package target built from the trial's folder"
rm "$fixture/Package.swift"
judge check-trial "${reach}cannot read Package\\.swift" "Package.swift taken out"

# Bundle identifiers: the app's, however written, or none that can be read.
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER:) .*$' '\1 "com.mattogrady.operand"'
judge check-trial "${reach}Trial/project\\.yml gives the trial com\\.mattogrady\\.operand, the app's" "the app's identifier, quoted, in the trial's spec"
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER:) .*$' '\1 com.mattogrady.operand # planted'
judge check-trial "${reach}Trial/project\\.yml gives the trial com\\.mattogrady\\.operand, the app's" "the app's identifier, with a comment, in the trial's spec"
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER:) .*$' '\1 com.mattogrady.Operand'
judge check-trial "${reach}Trial/project\\.yml gives the trial com\\.mattogrady\\.Operand, the app's" "the app's identifier in another case in the trial's spec"
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER:) .*$' '\1 ""'
judge check-trial "${reach}Trial/project\\.yml sets the bundle identifier '', which is not one" "an empty identifier in the trial's spec"
edit Trial/project.yml '^        PRODUCT_BUNDLE_IDENTIFIER: .*\n' ''
judge check-trial "${reach}Trial/project\\.yml sets PRODUCT_BUNDLE_IDENTIFIER on 0 lines" "no identifier in the trial's spec"
edit App/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER:) (.*)$' '\1 "\2"'
edit $project '^(\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER =) .*;$' '\1 com.mattogrady.operand;'
judge check-trial "${reach}line [0-9]+ of Trial/.*project\\.pbxproj gives the trial com\\.mattogrady\\.operand, the app's" "the app's identifier quoted in its spec and set in the trial's project"
# The plant is the literal text $(APP_IDENTIFIER), a build setting.
# shellcheck disable=SC2016
edit $project '^(\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER =) .*;$' '\1 "$(APP_IDENTIFIER)";'
judge check-trial "${reach}line [0-9]+ of Trial/.*project\\.pbxproj sets the bundle identifier '\\\$\\(APP_IDENTIFIER\\)', which is not one" "an identifier built from a variable in the trial's project"
edit $project '^(\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER =) .*;$' '\1 "";'
judge check-trial "${reach}line [0-9]+ of Trial/.*project\\.pbxproj sets the bundle identifier '', which is not one" "an empty identifier in the trial's project"
edit $project '^\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;\n' ''
edit $project '^\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;\n' ''
judge check-trial "${reach}no build settings in Trial/.*project\\.pbxproj set a bundle identifier" "no identifier in the trial's project"
rm "$fixture/$project"
judge check-trial "${reach}cannot read Trial/.*project\\.pbxproj" "the trial's project taken out"

# A setting in a form the check does not read is refused.
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER: .*)$' '\1\n        PRODUCT_BUNDLE_IDENTIFIER[sdk=iphoneos*]: com.mattogrady.operand'
judge check-trial "${reach}Trial/project\\.yml:[0-9]+ sets PRODUCT_BUNDLE_IDENTIFIER in a form" "a conditional identifier in the trial's spec"
edit $project '^(\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;)$' '\1\n\t\t\t\t"PRODUCT_BUNDLE_IDENTIFIER[sdk=iphoneos*]" = com.mattogrady.operand;'
judge check-trial "${reach}Trial/.*project\\.pbxproj:[0-9]+ sets PRODUCT_BUNDLE_IDENTIFIER in a form" "a conditional identifier in the trial's project"
plant check-trial "${reach}Config/Version\\.xcconfig:[0-9]+ sets PRODUCT_BUNDLE_IDENTIFIER" Config/Version.xcconfig 'PRODUCT_BUNDLE_IDENTIFIER = com.mattogrady.operand-trial'
# Keys written with an escape, and the key set on two lines of a spec.
edit $project '^\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;$' '\t\t\t\t"PRODUCT_BUNDLE_\\U0049DENTIFIER" = com.mattogrady.operand;'
judge check-trial "${reach}Trial/.*project\\.pbxproj:[0-9]+ is not a bare build setting" "a key written with an escape in one configuration of the trial's project"
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER: .*)$' '\1\n        "PRODUCT_BUNDLE_\\x49DENTIFIER": com.mattogrady.operand'
judge check-trial "${reach}Trial/project\\.yml:[0-9]+ has a quoted key" "a key written with an escape in the trial's spec"
edit Trial/project.yml '^(        PRODUCT_BUNDLE_IDENTIFIER: .*)$' '\1\n\1'
judge check-trial "${reach}Trial/project\\.yml sets PRODUCT_BUNDLE_IDENTIFIER on 2 lines" "the identifier set on two lines of the trial's spec"
# An identifier only the app's project carries, and the interpreter reached
# from the app's xcconfig.
edit $app_project '^(\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER =) .*;$' '\1 "com.mattogrady.operand-trial";'
judge check-trial "${reach}.* gives the trial com\\.mattogrady\\.operand-trial, the app's bundle identifier in line [0-9]+ of App/" "the trial's identifier in one configuration of the app's project"
# The plant is the literal text $(SRCROOT), a build setting.
# shellcheck disable=SC2016
plant check-trial "${reach}Config/Version\\.xcconfig:[0-9]+ names (\\.build/engine|python\\.xcframework)" Config/Version.xcconfig 'FRAMEWORK_SEARCH_PATHS = $(SRCROOT)/../.build/engine/python/Python.xcframework/ios-arm64'

# A file git ignores in the app's project, such as Xcode's own binary state,
# is not read, and does not fail the check.
state="$fixture/App/Operand.xcodeproj/project.xcworkspace/xcuserdata/fixture.xcuserdatad"
mkdir -p "$state"
printf '\377\376planted' > "$state/UserInterfaceState.xcuserstate"
if (cd "$fixture" && scripts/check_trial.sh) > "$scratch/log" 2>&1; then
	echo "scripts/check_trial.sh passes with an ignored binary file in the app's project"
else
	echo "$selftest: the trial check read a file git ignores:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
rm -rf "$fixture/App/Operand.xcodeproj/project.xcworkspace/xcuserdata"
# A word that holds "trial" inside it is not a name of the trial.
edit App/project.yml '^(        PRODUCT_NAME: Operand)$' '\1\n        INFOPLIST_KEY_CFBundleDisplayName: Industrial'
if (cd "$fixture" && scripts/check_trial.sh) > "$scratch/log" 2>&1; then
	echo "scripts/check_trial.sh passes a word in the app's spec that holds trial inside it"
else
	echo "$selftest: the trial check refused a word that holds trial inside it:" >&2
	cat "$scratch/log" >&2
	failed=1
fi
git -C "$fixture" reset -q --hard

# Warnings as errors, and the interpreter installed before the trial builds.
edit Trial/project.yml '^(        SWIFT_TREAT_WARNINGS_AS_ERRORS:) YES$' '\1 NO'
judge check-trial "${reach}Trial/project\\.yml does not set SWIFT_TREAT_WARNINGS_AS_ERRORS to YES" "warnings as errors off in the trial's spec"
edit Trial/project.yml '^        SWIFT_TREAT_WARNINGS_AS_ERRORS: YES\n' ''
judge check-trial "${reach}Trial/project\\.yml sets SWIFT_TREAT_WARNINGS_AS_ERRORS on 0 lines" "warnings as errors taken out of the trial's spec"
edit $project '^\t\t\t\tSWIFT_TREAT_WARNINGS_AS_ERRORS = YES;\n' ''
judge check-trial "${reach}the (Debug|Release) configuration of the EngineTrial target .* does not set SWIFT_TREAT_WARNINGS_AS_ERRORS" "warnings as errors taken out of one configuration of the trial's project"
edit $project '^\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;\n' ''
edit $project '^(\t\t\t\tSWIFT_TREAT_WARNINGS_AS_ERRORS =) YES;$' '\1 NO;'
judge check-trial "${reach}the (Debug|Release) configuration of the EngineTrial target .* does not set SWIFT_TREAT_WARNINGS_AS_ERRORS" "warnings as errors off in a configuration of the trial's target that sets no identifier"
edit $project '^\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = .*;\n' ''
judge check-trial "${reach}the (Debug|Release) configuration of the EngineTrial target .* sets no bundle identifier" "a configuration of the trial's target with no identifier"
edit Makefile '^build-trial: engine-bootstrap ' 'build-trial: '
judge check-trial "${reach}the Makefile's build-trial: line does not name engine-bootstrap" "engine-bootstrap taken out of build-trial's prerequisites"

# Through make lint: this check runs, and runs after another that fails.
edit .github/workflows/ci.yml '^permissions:\n  contents: read$' 'permissions: write-all'
edit Trial/project.yml '^(        SWIFT_TREAT_WARNINGS_AS_ERRORS:) YES$' '\1 NO'
judge lint "${reach}Trial/project\\.yml does not set SWIFT_TREAT_WARNINGS_AS_ERRORS to YES" "warnings as errors off in the trial's spec, beside a workflow that fails"

finish
