#!/bin/bash
# Installs Command Line Tools for Xcode 15.0-15.2 (Swift 5.9) on macOS 13.5 or newer,
# then builds and tests the package.
#
# Software Update offers only CLT 14.x on Ventura, and Apple serves newer CLT
# only after an Apple ID sign-in. CLT 15.3 and later need macOS 14, so the
# newest one Apple publishes before 15.3 (15.1 at least) is downloaded by hand:
#   https://developer.apple.com/download/all/?q=Command%20Line%20Tools%20for%20Xcode%2015
# Without a path the newest Command_Line_Tools_for_Xcode_15.0-15.2 image in ~/Downloads is used.
#
# Usage:
#   scripts/install-command-line-tools.sh [--check] [path/to/Command_Line_Tools_for_Xcode_15.1.dmg]
#   --check  verify the system and the image, install nothing.
set -euo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check" ]]; then
    CHECK_ONLY=1
    shift
fi

DOWNLOAD_URL="https://developer.apple.com/download/all/?q=Command%20Line%20Tools%20for%20Xcode%2015"
if [[ -n "${1:-}" ]]; then
    DMG="$1"
else
    DMG="$(ls -1 "$HOME"/Downloads/Command_Line_Tools_for_Xcode_15.[0-2]*.dmg 2>/dev/null | sort -V | tail -1 || true)"
fi
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

step "Checking the system"
os_version="$(sw_vers -productVersion)"
IFS=. read -r os_major os_minor _ <<< "$os_version"
if (( os_major < 13 || (os_major == 13 && ${os_minor:-0} < 5) )); then
    fail "CLT 15 requires macOS 13.5 or later; this Mac has $os_version."
fi
echo "macOS $os_version is supported."
echo "Current version: $(swift --version 2>&1 | head -1)"

if [[ -z "$DMG" || ! -f "$DMG" ]]; then
    echo "Disk image not found: ${DMG:-no Command_Line_Tools_for_Xcode_15.0-15.2 in ~/Downloads}"
    echo "Download 'Command Line Tools for Xcode 15.1' (requires signing in with an Apple ID)."
    echo "Versions 15.3 and later require macOS 14 and cannot be installed:"
    echo "  $DOWNLOAD_URL"
    open "$DOWNLOAD_URL" || true
    exit 1
fi

step "Mounting the disk image $(basename "$DMG")"
MOUNT_POINT="$(mktemp -d "${TMPDIR:-/tmp}/clt-mount.XXXXXX")"
cleanup() {
    hdiutil detach "$MOUNT_POINT" -quiet >/dev/null 2>&1 || true
    rmdir "$MOUNT_POINT" 2>/dev/null || true
}
trap cleanup EXIT
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$MOUNT_POINT" "$DMG" >/dev/null

PKG="$MOUNT_POINT/Command Line Tools.pkg"
[[ -f "$PKG" ]] || fail "The disk image does not contain 'Command Line Tools.pkg'."

step "Checking the package signature"
signature="$(pkgutil --check-signature "$PKG")"
grep -q "Status: signed Apple Software" <<< "$signature" \
    || fail "The package is not signed by Apple. Installation canceled."
echo "The package is signed by Apple."

step "Checking compatibility with this system"
# An empty list means the package refuses every volume, e.g. it needs a newer macOS.
volumes="$(installer -volinfo -pkg "$PKG" 2>&1 || true)"
grep -qx "/" <<< "$volumes" \
    || fail "The package cannot be installed on this system: it probably requires a newer macOS. Use version 15.0-15.2."
echo "The package is compatible with macOS $os_version."

if (( CHECK_ONLY )); then
    step "--check mode: ready to install, nothing was installed."
    exit 0
fi

step "Installing (an administrator password is required)"
sudo installer -pkg "$PKG" -target /

developer_dir="$(xcode-select -p 2>/dev/null || true)"
if [[ "$developer_dir" != "/Library/Developer/CommandLineTools" && ! -d "$developer_dir" ]]; then
    sudo xcode-select -s /Library/Developer/CommandLineTools
fi

step "Installed"
swift --version 2>&1 | head -1

step "swift build"
cd "$REPO_DIR"
swift build

step "swift test"
swift test
