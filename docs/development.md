# Development

## Build and run

Building requires a Mac with Swift 6.4 from Xcode or the Command Line Tools. The app uses Apple frameworks and builds without downloading any packages.

```sh
./scripts/build-app.sh
open .build/bradipo.app
```

To install it, drag the built `bradipo.app` into Applications.

## Test

Run `swift test` with Xcode selected. With the standalone Command Line Tools, supply the bundled Swift Testing plug-in path:

```sh
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

## Text and languages

bradipo's text is in `Sources/BradipoCore/Resources`, in a strings table for each language, whose keys are the English text. `swift test` checks that the table of each other language has a string for each English one, with the same arguments.

The text behind a setting's info button is inline Markdown, whose backticks mark code, as in `` `BRADIPO_EVENT` ``. The code shows in a monospaced font, and the tests check that it's the same in every language. In the right-to-left tables (`ar`, `he`, `fa`, and `ur`), a left-to-right mark (U+200E) sits before code that starts with punctuation, such as `` `#!/bin/sh` ``, so that it keeps its order. Keep the mark when you edit those strings.

A new language needs a folder there with both `Localizable.strings` and `Localizable.stringsdict`, and its code in `CFBundleLocalizations` in `Resources/Info.plist`. The tests check all three, and that the [README](../README.md) gives the number of languages there are.

## Icons

The menu bar uses a monochrome sloth in `Resources/MenuBarSloth.svg`. macOS tints it to match the menu bar. The break banner uses the color illustration in `Resources/Sloth.svg`.

The app icon is that illustration on a blue square. `Resources/bradipo.icon` is an Icon Composer icon with a layer for each shape of the sloth: its fur, face and eyes. That lets macOS darken, tint, or make clear each layer on its own, for the icon styles in **System Settings > Appearance**. `Resources/bradipo.icns` is a flat copy of the icon, as a fallback.

- **Changing the illustration.** Run `./scripts/make-icon.swift` to draw `bradipo.icns` from `Sloth.svg` again. Then update the layers of `bradipo.icon`, the SVGs in `Resources/bradipo.icon/Assets`. Each holds one path of `Sloth.svg`, so copy the paths you changed into them and keep their `<svg>` lines. Then compile the icon.
- **Changing the layers' colors, depth or glass.** Open `bradipo.icon` in Icon Composer, which comes with Xcode: choose **Xcode > Open Developer Tool > Icon Composer**. Then compile the icon.
- **Compiling the icon.** macOS reads the layered icon from `Resources/Assets.car`, which `build-app.sh` copies into the app as it is, so building doesn't need Xcode. Run `./scripts/compile-icon.sh` to make it again, which needs Xcode, and commit `Assets.car` with the files you changed. Use the Xcode that `DEVELOPER_DIR` names in `.github/workflows/ci.yml`, since another Xcode may compile one that doesn't match. Without it, take the one CI compiles, as below. Each compile gives some of the icon's images new names and checksums, so the script keeps `Assets.car` as it is when nothing else changed. CI compiles the icon too, and fails if the committed `Assets.car` doesn't match. Releases compile the icon themselves.

Without Xcode, open or update a pull request. CI fails its check of `Assets.car`, and uploads the icon it compiled as the `Assets.car` artifact of its run. Put it in `Resources` and commit it. CI can also fail this way when its Xcode changes, and then the artifact is the new `Assets.car` to commit. `<run-id>` is the number after `runs/` in the address of the run's page:

```sh
dir=$(mktemp -d)
gh run download <run-id> -R marcoieni/bradipo -n Assets.car -D "$dir"
mv "$dir/Assets.car" Resources/
```

## Release

Push a tag of the form `vMAJOR.MINOR.PATCH`:

```sh
git tag v0.2.0
git push origin v0.2.0
```

The release workflow runs the tests, builds bradipo with the tag's version, and publishes `bradipo-0.2.0.dmg` and `bradipo.tar.gz` on a GitHub release for the tag. You don't need to edit `Resources/Info.plist`: its version only applies to local builds.

- **Checks.** Before publishing, the workflow checks the signature, version, commit and identifier of the app in both files, that the app has the strings table of each language and the layered icon, and the disk image's shortcut to Applications.
- **Archive.** `bradipo.tar.gz` is for the Terminal command in the README's [Install](../README.md#install) section and for **Check for Updates…**, so its name stays the same in every release.
- **Debug symbols.** The app ships without them. For function names and lines in a crash report from a release, download the `bradipo-v0.2.0-dSYM` artifact of its workflow run. GitHub keeps it for the repository's artifact retention period, 90 days by default. A local build writes the symbols to `.build/release/bradipo.dSYM`.
- **Signing.** Releases are signed ad hoc and not notarized, which is why users of the disk image need the Gatekeeper step in [Install from the disk image](../README.md#install-from-the-disk-image). Notarizing requires a paid Apple Developer ID.
- **Release notes.** They link to the README's `#install` and `#install-from-the-disk-image` headings, so keep those two headings as they are.

To package and check a local build the same way, run:

```sh
./scripts/build-app.sh 0.2.0
./scripts/package-dmg.sh
./scripts/package-tarball.sh
./scripts/verify-archive.sh 0.2.0
```

### Homebrew cask

The cask lives in [marcoieni/homebrew-tap](https://github.com/marcoieni/homebrew-tap). After publishing, the **Update the Homebrew cask** job commits the new version and the checksum of the disk image there. It pushes with the `HOMEBREW_TAP_DEPLOY_KEY` secret, the private half of a deploy key with write access to the tap. If that job fails, re-run only the failed job.
