#!/bin/bash
# Puts the download link of a published version into README.md, between the
# "download:start" and "download:end" markers. Changes nothing else.
# .github/workflows/readme-download.yml runs it after each release.
#
# Usage: scripts/update-readme-download.sh <owner/repo> <version> [<readme>]
#   e.g. scripts/update-readme-download.sh someone/mac-paste-cache 0.1.0
set -euo pipefail

fail() { echo "Error: $*" >&2; exit 1; }

if (( $# < 2 || $# > 3 )); then
    echo "Usage: scripts/update-readme-download.sh <owner/repo> <version> [<readme>]" >&2
    exit 2
fi

REPO="$1"
VERSION="$2"
README="${3:-$(dirname "$0")/../README.md}"
START="<!-- download:start -->"
END="<!-- download:end -->"

[[ "$REPO" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || fail "the repository must look like owner/repo, not \"$REPO\"."
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "the version must look like 0.1.0, not \"$VERSION\"."
[[ -f "$README" ]] || fail "$README does not exist."

line_of() {
    local lines
    lines="$(grep -nFx -- "$1" "$README" | cut -d: -f1 || true)"
    [[ "$lines" =~ ^[0-9]+$ ]] || fail "$README must contain the line \"$1\" exactly once."
    echo "$lines"
}
FIRST="$(line_of "$START")"
LAST="$(line_of "$END")"
(( FIRST < LAST )) || fail "the download markers in $README are in the wrong order."

RELEASES="https://github.com/$REPO/releases"
# The name is set by package.sh.
DMG="$RELEASES/download/v$VERSION/MacPasteCache-$VERSION.dmg"

UPDATED="$(mktemp "${TMPDIR:-/tmp}/readme.XXXXXX")"
trap 'rm -f "$UPDATED"' EXIT
{
    head -n "$FIRST" "$README"
    echo "**[Download Mac Paste Cache $VERSION]($DMG)** (macOS 13 or later, Intel and Apple Silicon)"
    echo
    echo "[Release notes]($RELEASES/tag/v$VERSION) · [SHA-256 checksum]($DMG.sha256)"
    tail -n "+$LAST" "$README"
} > "$UPDATED"
# Not mv, which would replace the file's permissions.
cat "$UPDATED" > "$README"
echo "Done: the download link points to $VERSION"
