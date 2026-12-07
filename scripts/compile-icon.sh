#!/bin/sh
# Usage: scripts/compile-icon.sh
# Compiles the app icon, Resources/bradipo.icon, into Resources/Assets.car, the
# file macOS reads it from. Run it after changing the icon, in Icon Composer or
# with scripts/make-icon.swift, and commit Assets.car with it.
# scripts/build-app.sh copies Assets.car as it is, so a build doesn't need Xcode.
#
# It needs actool, which comes with Xcode and not with the Command Line Tools.
# Without Xcode, open or update a pull request, and take the Assets.car artifact
# of its CI run, as docs/development.md describes.
set -eu
cd "$(dirname "$0")/.."
car=Resources/Assets.car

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

# Writes to $2 what the asset catalog $1 holds, without what changes from one
# compile to the next: the names and digests that actool gives the icon's flat
# images, and the header with the time of the compile. Only the header's
# platform version is kept. assetutil writes to a file of its own, so that it
# fails when it can't read $1, rather than compare two empty files.
contents() {
    assetutil --info "$1" >"$2.json" &&
        jq -S '[.[0].PlatformVersion] + (.[1:] | map(if .AssetType == "Icon Image" then del(.RenditionName, .SHA1Digest) else . end)) | sort' \
            "$2.json" >"$2"
}

# Stop when the icon compiled to an Assets.car that can't be read.
contents "$out/Assets.car" "$out/compiled"
# Keep the committed Assets.car when the icon compiles to the same one, so it
# doesn't change for nothing. One that can't be read is replaced.
if [ -e "$car" ] && contents "$car" "$out/committed"; then
    if cmp -s "$out/committed" "$out/compiled"; then
        echo "Kept $car, since compiling bradipo.icon gives the same icon"
        exit 0
    fi
    # Show what changed: the icon, or the Xcode that compiled it.
    diff "$out/committed" "$out/compiled" || true
fi
cp "$out/Assets.car" "$car"
echo "Wrote $car"
