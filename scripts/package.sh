#!/bin/bash
# Builds the universal app and packs it into a disk image for distribution:
#   build/release/MacPasteCache-<version>.dmg and its .sha256 file.
#
# SIGN_IDENTITY   "Developer ID Application: ..." certificate, see build-app.sh.
# NOTARY_PROFILE  profile saved with "xcrun notarytool store-credentials". If set,
#                 the image is notarized by Apple. This uploads it to Apple.
# Without them macOS blocks the first start on other Macs until the user allows it.
set -euo pipefail

cd "$(dirname "$0")/.."

fail() { echo "Error: $*" >&2; exit 1; }

if (( $# > 0 )); then
    echo "Usage: scripts/package.sh" >&2
    exit 2
fi

IDENTITY="${SIGN_IDENTITY:--}"
PROFILE="${NOTARY_PROFILE:-}"
if [[ -n "$PROFILE" && "$IDENTITY" != "Developer ID Application"* ]]; then
    fail "notarization requires SIGN_IDENTITY to be a Developer ID Application certificate."
fi

OUTPUT="build/release"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/macpastecache.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

scripts/build-app.sh --universal --output "$STAGE"
APP="$STAGE/Mac Paste Cache.app"

lipo "$APP/Contents/MacOS/MacPasteCache" -verify_arch arm64 x86_64 \
    || fail "the app does not support both Intel and Apple Silicon."

# Build paths contain the name of the user's account.
if LC_ALL=C grep -rqaF "$PWD" "$APP"; then
    fail "the app contains the path to the project folder: $PWD"
fi

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
NAME="MacPasteCache-$VERSION.dmg"
DMG="$OUTPUT/$NAME"

# The user drags the app onto this link to install it.
ln -s /Applications "$STAGE/Applications"

mkdir -p "$OUTPUT"
rm -f "$DMG" "$DMG.sha256"
hdiutil create -quiet -volname "Mac Paste Cache" -srcfolder "$STAGE" -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"

if [[ "$IDENTITY" != "-" ]]; then
    codesign --force --sign "$IDENTITY" --timestamp "$DMG"
fi
if [[ -n "$PROFILE" ]]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
    # Fails if Apple rejected the image.
    xcrun stapler staple "$DMG"
fi

# Last, because signing and stapling change the image.
(cd "$OUTPUT" && shasum -a 256 "$NAME" > "$NAME.sha256")

echo "Done: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
if [[ -z "$PROFILE" ]]; then
    echo "The disk image is not notarized: on other Macs the first launch must be allowed in System Settings."
fi
