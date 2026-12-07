#!/bin/sh
# Usage: scripts/compile-icon.sh [OUTPUT]
# Compiles the app icon, Resources/bradipo.icon, into Resources/Assets.car, the
# file macOS reads it from, or into OUTPUT, relative to the repository. Run it
# after changing the icon, in Icon Composer or with scripts/make-icon.swift, and
# commit Assets.car with it.
#
# It needs actool, which comes with Xcode and not with the Command Line Tools.
# Without Xcode, push the branch: CI runs this and uploads the result as the
# Assets.car artifact of its run.
set -eu
cd "$(dirname "$0")/.."
output=${1-Resources/Assets.car}

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
xcrun actool Resources/bradipo.icon --compile "$out" \
    --platform macosx --target-device mac --minimum-deployment-target "$minimum" \
    --app-icon bradipo --output-partial-info-plist "$out/Info.plist" \
    --output-format human-readable-text --errors --warnings
cp "$out/Assets.car" "$output"
echo "Wrote $output"
