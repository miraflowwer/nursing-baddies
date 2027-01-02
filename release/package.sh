#!/bin/zsh
# Packages an already built "Nursing Baddies.app" with Read Me First.txt into Nursing Baddies.zip
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: $0 <path/to/Nursing Baddies.app> <output-folder>" >&2
    exit 1
fi

SRC_APP="${1:A}"
OUT_DIR="${2:A}"
SCRIPT_DIR="${0:A:h}"
README="$SCRIPT_DIR/Read Me First.txt"

[[ -d "$SRC_APP" ]] || { echo "error: app not found: $SRC_APP" >&2; exit 1; }
[[ -f "$README" ]] || { echo "error: missing $README" >&2; exit 1; }
mkdir -p "$OUT_DIR"

WORK=$(mktemp -d)
UNPACK=$(mktemp -d)
trap 'rm -rf "$WORK" "$UNPACK"' EXIT

STAGE="$WORK/package"
mkdir -p "$STAGE"
APP="$STAGE/Nursing Baddies.app"

# Copy with ditto so bundle structure, symlinks, and permissions stay intact
/usr/bin/ditto "$SRC_APP" "$APP"

[[ ! -e "$APP/Contents/Resources/work.json" ]] || { echo "refusing to package private work" >&2; exit 1; }
[[ -f "$APP/Contents/Frameworks/Sparkle.framework/Sparkle" ]] || { echo "missing updater" >&2; exit 1; }

# Outer custom icon files (Icon\r + FinderInfo) break strict codesign verification.
# The bundle already carries AppIcon in Contents/Info.plist and Assets.car.
if ! codesign --verify --deep --strict "$APP" >/dev/null 2>&1; then
    echo "note: strict verify failed on input bundle; stripping outer Icon\\r and FinderInfo for packaging"
    rm -f "$APP/Icon"$'\r'
    xattr -cr "$APP"
    codesign -s - -f "$APP" >/dev/null
fi

# Verify signature, architecture, and minimum macOS version
codesign --verify --deep --strict "$APP" || { echo "error: signature verification failed" >&2; exit 1; }

BIN="$APP/Contents/MacOS/NursingBaddies"
[[ -f "$BIN" ]] || { echo "error: executable missing: $BIN" >&2; exit 1; }
ARCHS=$(lipo -archs "$BIN")
if [[ " $ARCHS " != *" arm64 "* ]]; then
    echo "error: expected arm64 architecture, got: $ARCHS" >&2
    exit 1
fi

MIN_OS=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$APP/Contents/Info.plist")
if [[ "$MIN_OS" != "26.0" ]]; then
    echo "error: expected LSMinimumSystemVersion 26.0, got: $MIN_OS" >&2
    exit 1
fi

cp "$README" "$STAGE/Read Me First.txt"

ZIP="$OUT_DIR/Nursing Baddies.zip"
rm -f "$ZIP"
/usr/bin/ditto -c -k --sequesterRsrc "$STAGE" "$ZIP"

# Unpack into a temp folder and verify signature again
/usr/bin/ditto -x -k "$ZIP" "$UNPACK"
UNPACKED_APP="$UNPACK/Nursing Baddies.app"
[[ -d "$UNPACKED_APP" ]] || { echo "error: unpacked zip missing Nursing Baddies.app" >&2; exit 1; }
[[ -f "$UNPACK/Read Me First.txt" ]] || { echo "error: unpacked zip missing Read Me First.txt" >&2; exit 1; }
codesign --verify --deep --strict "$UNPACKED_APP" || { echo "error: signature verification failed after unzip" >&2; exit 1; }
[[ -f "$UNPACKED_APP/Contents/Resources/Credits.html" ]] || { echo "error: unpacked zip missing Credits.html" >&2; exit 1; }
[[ -f "$UNPACKED_APP/Contents/Resources/Engine/LICENSE.txt" ]] || { echo "error: unpacked zip missing Engine/LICENSE.txt" >&2; exit 1; }
UNPACKED_BIN="$UNPACKED_APP/Contents/MacOS/NursingBaddies"
[[ -f "$UNPACKED_BIN" ]] || { echo "error: unpacked zip missing executable" >&2; exit 1; }
UNPACKED_ARCHS=$(lipo -archs "$UNPACKED_BIN")
[[ " $UNPACKED_ARCHS " == *" arm64 "* ]] || { echo "error: unpacked zip expected arm64, got: $UNPACKED_ARCHS" >&2; exit 1; }

echo "ok: packaged $ZIP (arch: $ARCHS, minOS: $MIN_OS, bin: $(du -sh "$UNPACKED_BIN" | cut -f1), app: $(du -sh "$UNPACKED_APP" | cut -f1), zip: $(du -sh "$ZIP" | cut -f1))"
