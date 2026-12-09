# OpenClip

A simple, free snipping tool for macOS. No ads, no upgrades.

- **Rectangle** snip: drag to select an area (Esc cancels)
- **Window** snip: hover a window to highlight it, click to capture the whole window
- **Full screen** snip: the display your mouse is on
- **Timer**: no delay, 3, 5 or 10 seconds, so you can open menus first
- **Copy** to the clipboard (⌘C) or **Save** as PNG or JPEG (⌘S)
- **Global shortcut**: ⌃⌥⌘S by default; change it from the OpenClip menu

## Install

Requires macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```sh
./scripts/build-app.sh --install
```

This builds `build/OpenClip.app` and copies it to `/Applications`. Drop `--install`
to only build it.

## Permission

On first use macOS asks for Screen Recording permission. Enable OpenClip under
System Settings ▸ Privacy & Security ▸ Screen & System Audio Recording, then reopen the app.

The build script signs the app with a self-signed "OpenClip Local Signing" certificate, which it
creates on first run in its own keychain under `~/Library/Application Support/OpenClip/Signing`.
That keeps the app's identity stable, so macOS remembers the permission across rebuilds.
To sign with a different identity instead:

```sh
SIGN_IDENTITY="Your Certificate Name" ./scripts/build-app.sh --install
```

If System Settings still shows an old OpenClip entry, clear it and grant access once more:

```sh
tccutil reset ScreenCapture com.openclip.app
```

## Development

```sh
swift build        # debug build
swift run          # run without bundling
```
