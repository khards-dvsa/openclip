<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="OpenClip icon">
</p>

<h1 align="center">OpenClip</h1>

<p align="center">
  A free, open-source snipping tool for macOS, inspired by the Windows 11 Snipping Tool.<br>
  No ads, no upgrades, no accounts, no tracking.
</p>

<p align="center">
  <a href="https://github.com/khards-dvsa/openclip/releases/latest/download/OpenClip.dmg"><b>Download OpenClip for Mac</b></a>
  ·
  <a href="https://github.com/khards-dvsa/openclip/releases">All releases</a>
</p>

<p align="center">
  <a href="https://github.com/khards-dvsa/openclip/actions/workflows/build.yml"><img src="https://github.com/khards-dvsa/openclip/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://github.com/khards-dvsa/openclip/releases/latest"><img src="https://img.shields.io/github/v/release/khards-dvsa/openclip" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-green" alt="MIT licence"></a>
</p>

## Features

- **Rectangle snip**: drag to select any area of the screen.
- **Window snip**: hover over a window to highlight it, then click to capture the whole window.
- **Full-screen snip**: capture the display your pointer is on.
- **Timer**: wait 3, 5 or 10 seconds before snipping, so you can open menus or tooltips first.
- **Copy** to the clipboard, or **save** as PNG or JPEG.
- **Global shortcut**: start a snip from any app with ⌃⌥⌘S, or choose your own.
- Works across multiple displays, on Apple silicon and Intel Macs.

## Install

You need macOS 14 (Sonoma) or later.

1. Download [**OpenClip.dmg**](https://github.com/khards-dvsa/openclip/releases/latest/download/OpenClip.dmg).
2. Open it and drag **OpenClip** into **Applications**.
3. Open OpenClip from Applications.

### "Apple could not verify OpenClip…"

OpenClip is free, so it isn't signed with a paid Apple Developer ID or notarised by Apple. The first
time you open it, macOS blocks it. To allow it once:

1. In the warning, click **Done** (not *Move to Bin*).
2. Open **System Settings ▸ Privacy & Security**.
3. Scroll down to the message about OpenClip and click **Open Anyway**, then confirm.

If you're comfortable with Terminal, this does the same thing:

```sh
xattr -dr com.apple.quarantine /Applications/OpenClip.app
```

You can check the download against the `OpenClip.dmg.sha256` file on the release page:
`shasum -a 256 ~/Downloads/OpenClip.dmg`. If you'd rather not trust a download, [build it
yourself](#build-from-source).

### Screen Recording permission

macOS asks for permission the first time you take a snip. Turn on **OpenClip** under
**System Settings ▸ Privacy & Security ▸ Screen & System Audio Recording**, then quit and reopen
OpenClip.

## Using OpenClip

1. Choose a mode: **Rectangle**, **Window** or **Full screen**.
2. Optionally choose a delay.
3. Press **New** (or ⌘N). After a snip, the image appears in the window, ready to copy or save.

| Shortcut | Action |
| --- | --- |
| ⌃⌥⌘S | Start a new snip from any app (global) |
| ⌘N | New snip |
| ⌘C | Copy the snip to the clipboard |
| ⌘S | Save the snip as PNG or JPEG |
| Esc | Cancel a snip in progress |

To change the global shortcut, choose **OpenClip ▸ Set Global Shortcut…** and press the new key
combination. It needs at least one of ⌘, ⌥ or ⌃.

## Privacy

OpenClip never connects to the internet. It has no ads, analytics or accounts. Snips stay in
memory until you copy or save them, and they're only written where you choose to save them.

## Updating

Download the latest DMG and replace the app in Applications.

Release builds aren't signed with a stable Developer ID, so after an update macOS may ask for
Screen Recording permission again. If System Settings shows OpenClip as already allowed but it
still can't capture, reset the permission and allow it once more:

```sh
tccutil reset ScreenCapture com.openclip.app
```

## Build from source

You need macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`). Full Xcode
isn't required.

```sh
git clone https://github.com/khards-dvsa/openclip.git
cd openclip
./scripts/build-app.sh --install
```

This builds a universal `build/OpenClip.app` and copies it to `/Applications`. Leave out
`--install` to only build it.

To keep the Screen Recording permission across rebuilds, the script signs the app with a
self-signed "OpenClip Local Signing" certificate. It creates the certificate on first run, in its
own keychain under `~/Library/Application Support/OpenClip/Signing`; your login keychain isn't
touched. To use a different identity, set `SIGN_IDENTITY` (use `-` for ad hoc):

```sh
SIGN_IDENTITY="Your Certificate Name" ./scripts/build-app.sh --install
```

For development:

```sh
swift build   # debug build
swift run     # run without bundling (captures use your terminal's Screen Recording permission)
```

### Project layout

| Path | Purpose |
| --- | --- |
| `Sources/OpenClip/` | The app (AppKit and SwiftUI, ScreenCaptureKit for capture) |
| `Resources/Info.plist` | Bundle metadata |
| `scripts/build-app.sh` | Builds, signs and optionally installs `OpenClip.app` |
| `scripts/make-dmg.sh` | Packages the app into `build/OpenClip.dmg` |
| `scripts/make-icon.swift` | Draws the app icon |

### Releasing

Every push and pull request is built by GitHub Actions. To publish a release, tag a version and
push the tag:

```sh
git tag v1.1.0
git push origin v1.1.0
```

The workflow stamps the version into the app, then attaches `OpenClip.dmg` and its checksum to a
new GitHub release.

## Contributing

Issues and pull requests are welcome. Please keep OpenClip simple, free and offline.

## Licence

[MIT](LICENSE) © Keith Hards
