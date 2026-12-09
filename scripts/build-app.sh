#!/usr/bin/env bash
# Builds build/OpenClip.app. Pass --install to also copy it to /Applications.
# Set VERSION (e.g. 1.2.0) to stamp the app's version; otherwise Resources/Info.plist's is used.
#
# The app is signed with a self-signed "OpenClip Local Signing" certificate, created on first run
# in its own keychain, so macOS keeps the Screen Recording permission across rebuilds.
# Set SIGN_IDENTITY to sign with another identity from your keychains instead ("-" for ad hoc).
set -euo pipefail

APP_NAME="OpenClip"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/$APP_NAME.app"

if [[ -n "${VERSION:-}" && ! "$VERSION" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]]; then
    echo "VERSION must look like 1.2.3 (got '$VERSION')" >&2
    exit 1
fi

LOCAL_IDENTITY="OpenClip Local Signing"
SIGNING_DIR="$HOME/Library/Application Support/OpenClip/Signing"
SIGNING_KEYCHAIN="$SIGNING_DIR/signing.keychain-db"
SIGNING_PASSWORD_FILE="$SIGNING_DIR/keychain-password"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

has_local_identity() {
    [[ -f "$SIGNING_KEYCHAIN" && -f "$SIGNING_PASSWORD_FILE" ]] &&
        security unlock-keychain -p "$(cat "$SIGNING_PASSWORD_FILE")" "$SIGNING_KEYCHAIN" 2>/dev/null &&
        security find-identity -p codesigning "$SIGNING_KEYCHAIN" | grep -q "\"$LOCAL_IDENTITY\""
}

create_local_identity() {
    echo "    creating a self-signed certificate (one time only)"
    if [[ -f "$SIGNING_KEYCHAIN" ]]; then security delete-keychain "$SIGNING_KEYCHAIN" 2>/dev/null || true; fi
    rm -rf "$SIGNING_DIR"
    mkdir -p "$SIGNING_DIR"
    chmod 700 "$SIGNING_DIR"

    local password
    password="$(/usr/bin/openssl rand -hex 24)"
    (umask 077 && printf '%s' "$password" > "$SIGNING_PASSWORD_FILE")

    cat > "$WORK/cert.cnf" <<EOF
[req]
distinguished_name = dn
prompt = no
x509_extensions = ext
[dn]
CN = $LOCAL_IDENTITY
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$WORK/cert.cnf" \
        -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
        -name "$LOCAL_IDENTITY" -out "$WORK/identity.p12" -passout pass:"$password"

    # create-keychain can add the new keychain to the search list; keep the user's list as it was.
    local search_list=() line
    while IFS= read -r line; do
        line="${line#*\"}"
        search_list+=("${line%\"*}")
    done < <(security list-keychains -d user)
    security create-keychain -p "$password" "$SIGNING_KEYCHAIN"
    if ((${#search_list[@]})); then security list-keychains -d user -s "${search_list[@]}"; fi

    security set-keychain-settings "$SIGNING_KEYCHAIN"
    security unlock-keychain -p "$password" "$SIGNING_KEYCHAIN"
    security import "$WORK/identity.p12" -k "$SIGNING_KEYCHAIN" -P "$password" -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$SIGNING_KEYCHAIN" >/dev/null
}

cd "$ROOT"

echo "==> Building (release)"
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
    echo "    universal binary (arm64 + x86_64)"
else
    ARCH_FLAGS=()
    echo "    universal build unavailable, building for this Mac only"
    swift build -c release
fi
BIN="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)/$APP_NAME"

echo "==> Generating icon"
swiftc -O "$ROOT/scripts/make-icon.swift" -o "$WORK/make-icon"
"$WORK/make-icon" "$WORK/AppIcon.iconset"
iconutil -c icns "$WORK/AppIcon.iconset" -o "$WORK/AppIcon.icns"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$WORK/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
if [[ -n "${VERSION:-}" ]]; then
    echo "    version: $VERSION"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" \
        -c "Set :CFBundleVersion $VERSION" "$APP/Contents/Info.plist"
fi

echo "==> Signing"
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    echo "    identity: $SIGN_IDENTITY"
    codesign --force --sign "$SIGN_IDENTITY" "$APP"
else
    has_local_identity || create_local_identity
    echo "    identity: $LOCAL_IDENTITY"
    codesign --force --sign "$LOCAL_IDENTITY" --keychain "$SIGNING_KEYCHAIN" "$APP"
fi
codesign --verify --strict "$APP"

if [[ "${1:-}" == "--install" ]]; then
    echo "==> Installing to /Applications"
    rm -rf "/Applications/$APP_NAME.app"
    ditto "$APP" "/Applications/$APP_NAME.app"
    echo "Installed /Applications/$APP_NAME.app"
else
    echo "Built $APP  (run with: open \"$APP\", or rebuild with --install)"
fi
