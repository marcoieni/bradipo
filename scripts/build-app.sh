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
# One app for both Apple silicon and Intel Macs, so that there's a single disk
# image and a single archive, whose name Check for Updates relies on.
swift_build() { swift build -c release --arch arm64 --arch x86_64 "$@"; }
# Pass the SDK to Clang when linking so AppKit can enable behavior for apps built
# with that SDK. Otherwise SwiftPM records the deployment target as the SDK too.
swift_build --product bradipo \
    -Xswiftc -Xclang-linker -Xswiftc "-isysroot$(xcrun --sdk macosx --show-sdk-path)"
bin_dir=$(swift_build --show-bin-path)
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
# release.yml keeps. Symbolication only uses a dSYM with the app's UUID, and
# each architecture has its own, so the dSYM must be there and have both.
strip -N -o "$contents/MacOS/bradipo" "$bin_dir/bradipo"
uuids() { dwarfdump --uuid "$1" | cut -d' ' -f2,3 | sort; }
dsym=$(uuids .build/release/bradipo.dSYM)
expected=$(uuids "$contents/MacOS/bradipo")
if [ -z "$dsym" ] || [ "$dsym" != "$expected" ]; then
    echo ".build/release/bradipo.dSYM has UUIDs ${dsym:-(none)}, expected ${expected:-(none)}" >&2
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
cp Resources/Sloth.svg Resources/MenuBarSloth.svg Resources/bradipo.icns "$contents/Resources/"
# macOS shows the layers of the app icon, Resources/bradipo.icon, from the app's Assets.car, and the flat bradipo.icns
# without it. actool compiles Assets.car, and comes only with Xcode. It also writes a bradipo.icns of its own and an
# Info.plist with the CFBundleIconName that Resources/Info.plist already has, so only Assets.car goes in the app.
if xcrun --find actool >/dev/null 2>&1; then
    icon=.build/icon
    rm -rf "$icon"
    mkdir "$icon"
    minimum=$(plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
    icon_name=$(plutil -extract CFBundleIconName raw -o - Resources/Info.plist)
    xcrun actool Resources/bradipo.icon --compile "$icon" \
        --platform macosx --target-device mac --minimum-deployment-target "$minimum" \
        --app-icon "$icon_name" --output-partial-info-plist "$icon/Info.plist" \
        --output-format human-readable-text --errors --warnings
    cp "$icon/Assets.car" "$contents/Resources/"
else
    echo "warning: actool comes only with Xcode, so the app gets the flat bradipo.icns." \
        "If Xcode is installed, select it with xcode-select -s or DEVELOPER_DIR." >&2
fi
# bradipo's text is in BradipoCore's resources, which swift build puts in a bundle of their own. The code that it
# generates to find them looks in the app's Resources, and stops bradipo if they aren't there. They're a folder like the
# app's other resources, so the app's signature seals their files.
cp -R "$bin_dir/bradipo_BradipoCore.bundle" "$contents/Resources/"
codesign --force --sign - "$app"
echo "Built $app"
