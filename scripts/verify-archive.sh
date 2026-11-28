#!/bin/sh
# Usage: scripts/verify-archive.sh [MAJOR.MINOR.PATCH]
# Checks the app in .build/bradipo.tar.gz from scripts/package-tarball.sh
# before a release publishes it, since Check for Updates refuses an app whose
# signature isn't valid or whose version isn't the release's. Without an
# argument, it expects the version in Resources/Info.plist, which
# scripts/build-app.sh keeps without one.
set -eu
cd "$(dirname "$0")/.."

version=${1-}
if [ -n "$version" ] && ! printf '%s\n' "$version" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+'; then
    echo "usage: $0 [MAJOR.MINOR.PATCH]" >&2
    exit 64
fi
if [ -z "$version" ]; then
    version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
fi

# On Actions, the app must carry the commit the workflow runs for.
commit=${GITHUB_SHA-}
if [ -z "$commit" ] && [ -e .git ]; then
    commit=$(git rev-parse --verify 'HEAD^{commit}')
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
tar -xzf .build/bradipo.tar.gz -C "$stage"
app=$stage/bradipo.app
info=$app/Contents/Info.plist

if ! codesign --verify --strict "$app"; then
    echo "The app in .build/bradipo.tar.gz doesn't have a valid signature" >&2
    exit 1
fi
found=$(plutil -extract CFBundleShortVersionString raw -o - "$info" 2>/dev/null) || found=
if [ "$found" != "$version" ]; then
    echo "The app in .build/bradipo.tar.gz has version ${found:-(none)}, expected $version" >&2
    exit 1
fi
# Settings links to this commit, and an app left from another build has another.
found=$(plutil -extract BradipoGitCommit raw -o - "$info" 2>/dev/null) || found=
if [ "$found" != "$commit" ]; then
    echo "The app in .build/bradipo.tar.gz has commit ${found:-(none)}, expected ${commit:-(none)}" >&2
    exit 1
fi
# tar copies a quarantine stored in the archive onto the app it extracts, so
# the Terminal command would install a quarantined app. package-tarball.sh
# leaves extended attributes out of the archive, which avoids that.
if quarantine=$(xattr -p com.apple.quarantine "$app" 2>/dev/null); then
    echo "The app in .build/bradipo.tar.gz is quarantined: $quarantine" >&2
    exit 1
fi
echo "Verified bradipo $version in .build/bradipo.tar.gz"
