#!/bin/sh
# Usage: scripts/verify-archive.sh [MAJOR.MINOR.PATCH]
# Checks the app in both files a release publishes, before publishing them:
# .build/bradipo.tar.gz from scripts/package-tarball.sh, which the Terminal
# command in README.md and Check for Updates install, and
# .build/bradipo-<version>.dmg from scripts/package-dmg.sh, which Homebrew and
# Finder users install. Check for Updates refuses an app whose signature isn't
# valid or whose version or identifier isn't the one it expects, and users of
# the disk image should get the same app. Without an argument, it expects the
# version in Resources/Info.plist, which scripts/build-app.sh keeps without one.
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

# Checks the app at $1, which came from the file $2.
check_app() {
    app=$1 payload=$2
    if ! codesign --verify --strict "$app"; then
        echo "The app in $payload doesn't have a valid signature" >&2
        exit 1
    fi
    if [ ! -x "$app/Contents/MacOS/bradipo" ]; then
        echo "The program in $payload isn't executable" >&2
        exit 1
    fi
    # Apple silicon and Intel Macs install the same files, and the signature of
    # an app built for only one of them is valid too. lipo in Xcode 27 fails when
    # given more than one architecture to verify.
    for arch in arm64 x86_64; do
        if ! lipo "$app/Contents/MacOS/bradipo" -verify_arch "$arch"; then
            echo "The program in $payload isn't built for $arch" >&2
            exit 1
        fi
    done
    check_key CFBundleShortVersionString version "$version"
    # Settings links to this commit, and an app left from another build has another.
    check_key BradipoGitCommit commit "$commit"
    # Installed copies only accept an update with their own identifier, so it
    # must never change.
    check_key CFBundleIdentifier identifier com.marcoieni.bradipo
    check_strings
    # build-app.sh compiles the layered icon only with Xcode, so a local build
    # without it has no Assets.car and shows the flat bradipo.icns. Actions
    # builds with Xcode, so there the app must have the layered icon that
    # CFBundleIconName names: the icon stack of that name in Assets.car. Flat
    # images of the icon have the name too.
    if [ -n "${GITHUB_ACTIONS-}" ]; then
        icon_name=$(plutil -extract CFBundleIconName raw -o - "$app/Contents/Info.plist" 2>/dev/null) || icon_name=
        if [ -z "$icon_name" ] || ! assetutil --info "$app/Contents/Resources/Assets.car" |
            jq -e --arg name "$icon_name" 'any(.[]; .Name == $name and .AssetType == "IconImageStack")' >/dev/null; then
            echo "The app in $payload doesn't have the layered icon that CFBundleIconName names, ${icon_name:-(none)}, in Assets.car" >&2
            exit 1
        fi
    fi
}

# Fails unless the app has the strings table of each language in
# Sources/BradipoCore/Resources, in the bundle that scripts/build-app.sh copies
# from swift build. Without the bundle, bradipo stops as it opens, and a
# signature made without the bundle, or without a table in it, is still valid.
check_strings() {
    bundle=$app/Contents/Resources/bradipo_BradipoCore.bundle
    if [ ! -d "$bundle" ]; then
        echo "The app in $payload doesn't have bradipo_BradipoCore.bundle" >&2
        exit 1
    fi
    for folder in Sources/BradipoCore/Resources/*.lproj; do
        for table in Localizable.strings Localizable.stringsdict; do
            name=${folder##*/}/$table
            if [ ! -f "$bundle/Contents/Resources/$name" ]; then
                echo "The app in $payload doesn't have $name" >&2
                exit 1
            fi
            if ! plutil -lint -s "$bundle/Contents/Resources/$name" >&2; then
                echo "The app in $payload has an unreadable $name" >&2
                exit 1
            fi
        done
    done
}

# Fails unless the key $1 in the app's Info.plist, called $2 in the message, is $3.
check_key() {
    found=$(plutil -extract "$1" raw -o - "$app/Contents/Info.plist" 2>/dev/null) || found=
    if [ "$found" != "$3" ]; then
        echo "The app in $payload has $2 ${found:-(none)}, expected ${3:-(none)}" >&2
        exit 1
    fi
}

# hdiutil sometimes fails to attach or detach on GitHub's macOS runners too
# (actions/runner-images#7522), so give it a few tries.
retry_hdiutil() {
    attempt=1
    until hdiutil "$@" >/dev/null; do
        [ "$attempt" -lt 3 ] || return 1
        attempt=$((attempt + 1))
        sleep 5
    done
}

stage=$(mktemp -d)
volume=$stage/volume
attached=
# The disk image is mounted inside the stage. On exit, detach it before
# removing the stage, and keep the stage if that fails, so rm never reaches
# into the volume.
cleanup() {
    if [ -n "$attached" ] && ! retry_hdiutil detach "$volume"; then
        echo "Couldn't detach the disk image at $volume, so $stage is left in place" >&2
        return
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

tar -xzf .build/bradipo.tar.gz -C "$stage"
check_app "$stage/bradipo.app" .build/bradipo.tar.gz
# tar copies a quarantine stored in the archive onto the app it extracts, so
# the Terminal command would install a quarantined app. package-tarball.sh
# leaves extended attributes out of the archive, which avoids that.
if quarantine=$(xattr -p com.apple.quarantine "$stage/bradipo.app" 2>/dev/null); then
    echo "The app in .build/bradipo.tar.gz is quarantined: $quarantine" >&2
    exit 1
fi

# Attach read-only, since the check only reads the volume, and hidden from
# Finder, so a local run doesn't show it.
dmg=.build/bradipo-$version.dmg
if ! retry_hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$volume" "$dmg"; then
    echo "Couldn't attach $dmg" >&2
    exit 1
fi
attached=1
check_app "$volume/bradipo.app" "$dmg"
# Installing from the disk image means dragging the app onto this shortcut.
found=$(readlink "$volume/Applications") || found=
if [ "$found" != /Applications ]; then
    echo "The Applications shortcut in $dmg points to ${found:-(nothing)}, expected /Applications" >&2
    exit 1
fi
echo "Verified bradipo $version in .build/bradipo.tar.gz and $dmg"
