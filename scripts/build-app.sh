#!/bin/bash
# Builds "Mac Paste Cache.app".
#
# Usage: scripts/build-app.sh [--universal] [--output <folder>]
#   --universal  for Intel and Apple Silicon; the default is this Mac's chip only
#   --output     where to put the app; the default is "build"
#
# The version comes from APP_VERSION, e.g. 0.1.0, or else from the latest git tag,
# e.g. v0.1.0. Without either it is 0.0.0.
#
# The build number comes from BUILD_NUMBER, or else is the number of git commits.
#
# SIGN_IDENTITY selects the signing certificate, e.g. "Apple Development: ...".
# Without it the app gets an ad-hoc signature, which is fine for this Mac, but
# macOS may forget granted permissions after each rebuild.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="${APP_VERSION:-}"
if [[ -z "$VERSION" ]]; then
    TAG="$(git describe --tags --abbrev=0 --match 'v*' 2>/dev/null || echo v0.0.0)"
    VERSION="${TAG#v}"
fi
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Error: the version must look like 0.1.0, not \"$VERSION\"." >&2
    exit 1
fi

BUILD="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 0)}"
if [[ ! "$BUILD" =~ ^[0-9]+$ ]]; then
    echo "Error: the build number must be a whole number, not \"$BUILD\"." >&2
    exit 1
fi

IDENTITY="${SIGN_IDENTITY:--}"
OUTPUT="build"
BUILD_FLAGS=(-c release)

while (( $# > 0 )); do
    case "$1" in
        --universal) BUILD_FLAGS+=(--arch arm64 --arch x86_64) ;;
        --output)
            OUTPUT="${2:?--output needs a folder}"
            shift
            ;;
        *)
            echo "Usage: scripts/build-app.sh [--universal] [--output <folder>]" >&2
            exit 2
            ;;
    esac
    shift
done

APP="$OUTPUT/Mac Paste Cache.app"

swift build "${BUILD_FLAGS[@]}"
BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MacPasteCache" "$APP/Contents/MacOS/MacPasteCache"
# Debug symbols contain build paths, and with them the name of the user's account.
strip -S "$APP/Contents/MacOS/MacPasteCache"
cp -R "$BIN_DIR/MacPasteCache_Localization.bundle" "$APP/Contents/Resources/"
cp Resources/MacPasteCache.icns Resources/MenuBarIcon.png Resources/MenuBarIcon@2x.png "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
        <string>zh-Hant</string>
        <string>es</string>
        <string>ar</string>
        <string>fr</string>
        <string>pt-BR</string>
        <string>ru</string>
        <string>de</string>
        <string>ja</string>
        <string>ko</string>
        <string>hi</string>
        <string>tr</string>
        <string>vi</string>
        <string>id</string>
        <string>it</string>
        <string>uk</string>
        <string>pl</string>
        <string>nl</string>
        <string>th</string>
    </array>
    <key>CFBundleExecutable</key>
    <string>MacPasteCache</string>
    <key>CFBundleIconFile</key>
    <string>MacPasteCache</string>
    <key>CFBundleIdentifier</key>
    <string>dev.macpastecache.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Mac Paste Cache</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

plutil -lint -s "$APP/Contents/Info.plist"
SIGN_FLAGS=(--force --sign "$IDENTITY")
if [[ "$IDENTITY" != "-" ]]; then
    # Notarization requires both.
    SIGN_FLAGS+=(--options runtime --timestamp)
fi
codesign "${SIGN_FLAGS[@]}" "$APP"
codesign --verify --strict "$APP"
echo "Done: $APP"
