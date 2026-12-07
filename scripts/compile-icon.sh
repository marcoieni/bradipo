#!/bin/sh
# Usage: scripts/compile-icon.sh [OUTPUT]
# Compiles the app icon, Resources/bradipo.icon, into Resources/Assets.car, the
# file macOS reads it from, or into OUTPUT, relative to the repository. Run it
# after changing the icon, in Icon Composer or with scripts/make-icon.swift, and
# commit Assets.car with it. scripts/build-app.sh copies Assets.car as it is, so
# a build doesn't need Xcode.
#
# It needs actool, which comes with Xcode and not with the Command Line Tools.
# Without Xcode, push the branch: CI runs this and uploads the result as the
# Assets.car artifact of its run.
set -eu
cd "$(dirname "$0")/.."
output=${1-Resources/Assets.car}

if ! xcrun --find actool >/dev/null 2>&1; then
    echo "Compiling bradipo.icon needs actool, which comes with Xcode. With Xcode installed but the Command Line Tools selected, select Xcode with xcode-select -s or DEVELOPER_DIR. Without Xcode, push the branch and take Assets.car from the artifacts of its CI run" >&2
    exit 1
fi
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
# The icon in Assets.car takes the name CFBundleIconName gives it in
# Resources/Info.plist. actool also writes a bradipo.icns of its own and an
# Info.plist with that name, which the app already has, so only Assets.car is
# kept.
icon_name=$(plutil -extract CFBundleIconName raw -o - Resources/Info.plist)
xcrun actool Resources/bradipo.icon --compile "$out" \
    --platform macosx --target-device mac --minimum-deployment-target "$minimum" \
    --app-icon "$icon_name" --output-partial-info-plist "$out/Info.plist" \
    --output-format human-readable-text --errors --warnings
cp "$out/Assets.car" "$output"
echo "Wrote $output"
