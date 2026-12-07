#!/bin/sh
# Usage: scripts/build-app.sh [MAJOR.MINOR.PATCH]
# A version argument replaces the one in Resources/Info.plist, so a release
# reports the version of its tag.
set -eu
cd "$(dirname "$0")/.."

version=${1-}
if [ -n "$version" ] && ! printf '%s\n' "$version" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+'; then
    echo "usage: $0 [MAJOR.MINOR.PATCH]" >&2
    exit 64
fi

commit=
if [ -e .git ]; then
    commit=$(git rev-parse --verify 'HEAD^{commit}')
fi
# Pass the SDK to Clang when linking so AppKit can enable behavior for apps built
# with that SDK. Otherwise SwiftPM records the deployment target as the SDK too.
swift build -c release --product bradipo \
    -Xswiftc -Xclang-linker -Xswiftc "-isysroot$(xcrun --sdk macosx --show-sdk-path)"
bin_dir=$(swift build -c release --show-bin-path)
app=.build/bradipo.app
contents="$app/Contents"
# Start from an empty bundle, so that files left by an earlier build aren't
# signed into this one.
rm -rf "$app"
mkdir -p "$contents/MacOS" "$contents/Resources"
# The symbol table is more than half of the executable, and the app doesn't
# need it to run. -N removes all of it: dyld binds through the chained fixups
# and the export trie, and Swift and Objective-C find types and methods in
# sections that strip leaves alone. Only the bundle's copy is stripped. Crash
# reports get function names and lines from the dSYM that swift build writes
# next to the unstripped executable, .build/release/bradipo.dSYM, which
# release.yml keeps. Symbolication only uses a dSYM with the app's UUID, so the
# dSYM must be there and have it.
strip -N -o "$contents/MacOS/bradipo" "$bin_dir/bradipo"
uuid() { dwarfdump --uuid "$1" | cut -d' ' -f2,3; }
dsym=$(uuid "$bin_dir/bradipo.dSYM")
expected=$(uuid "$contents/MacOS/bradipo")
if [ -z "$dsym" ] || [ "$dsym" != "$expected" ]; then
    echo "$bin_dir/bradipo.dSYM has UUID ${dsym:-(none)}, expected ${expected:-(none)}" >&2
    exit 1
fi
cp Resources/Info.plist "$contents/"
if [ -n "$commit" ]; then
    plutil -insert BradipoGitCommit -string "$commit" "$contents/Info.plist"
fi
if [ -n "$version" ]; then
    plutil -replace CFBundleShortVersionString -string "$version" "$contents/Info.plist"
    plutil -replace CFBundleVersion -string "$version" "$contents/Info.plist"
fi
# macOS shows the layers of the app icon from Assets.car, and the flat bradipo.icns without it. Assets.car is
# Resources/bradipo.icon compiled by scripts/compile-icon.sh, which needs Xcode, so a build copies it as it is.
cp Resources/Sloth.svg Resources/MenuBarSloth.svg Resources/Assets.car Resources/bradipo.icns "$contents/Resources/"
# bradipo's text is in BradipoCore's resources, which swift build puts in a bundle of their own. The code that it
# generates to find them looks in the app's Resources, and stops bradipo if they aren't there. They're a folder like the
# app's other resources, so the app's signature seals their files.
cp -R "$bin_dir/bradipo_BradipoCore.bundle" "$contents/Resources/"
codesign --force --sign - "$app"
echo "Built $app"
