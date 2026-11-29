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
# bradipo is idle nearly all the time, so optimize for size, not speed.
swift build -c release -Xswiftc -Osize --product bradipo
bin_dir=$(swift build -c release -Xswiftc -Osize --show-bin-path)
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
# reports get function names and lines from .build/release/bradipo.dSYM, which
# swift build writes for the unstripped executable, with the app's UUID.
strip -N -o "$contents/MacOS/bradipo" "$bin_dir/bradipo"
cp Resources/Info.plist "$contents/"
if [ -n "$commit" ]; then
    plutil -insert BradipoGitCommit -string "$commit" "$contents/Info.plist"
fi
if [ -n "$version" ]; then
    plutil -replace CFBundleShortVersionString -string "$version" "$contents/Info.plist"
    plutil -replace CFBundleVersion -string "$version" "$contents/Info.plist"
fi
cp Resources/Sloth.png Resources/bradipo.icns "$contents/Resources/"
codesign --force --sign - "$app"
echo "Built $app"
