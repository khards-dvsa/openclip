#!/usr/bin/env bash
# Packages build/OpenClip.app (from build-app.sh) into build/OpenClip.dmg with a drag-to-Applications
# layout, plus a SHA-256 checksum file.
set -euo pipefail

APP_NAME="OpenClip"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/$APP_NAME.app"
DMG="$ROOT/build/$APP_NAME.dmg"

if [[ ! -d "$APP" ]]; then
    echo "$APP not found; run scripts/build-app.sh first" >&2
    exit 1
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating $DMG"
rm -f "$DMG" "$DMG.sha256"
# hdiutil occasionally fails with "Resource busy" on CI machines, so retry a few times.
for attempt in 1 2 3; do
    if hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"; then
        break
    fi
    [[ $attempt == 3 ]] && exit 1
    echo "    hdiutil failed, retrying…"
    sleep 5
done
hdiutil verify -quiet "$DMG"

(cd "$(dirname "$DMG")" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
echo "Built $DMG"
