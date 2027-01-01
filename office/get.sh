#!/bin/zsh
# Takes the document converter out of the official ONLYOFFICE Mac app into ./Engine. Run once; build.sh copies it into the app.
# Pass --prune [EngineDir] to remove browser-only JS/WASM files from an Engine that is already on disk.
set -e; cd "${0:h}/.."; V=10.0.0; TEAM=2WH24U26GJ
prune() {
    local O="${1:-Engine}"
    # Verified unused with native engine (NATIVE_EDITOR_ENJINE); ChartStyles.js, path-boolean-min.js, and sdk-all.js stay.
    rm -f \
        "$O/editors/sdkjs/common/libfont/engine/fonts_ie.js" \
        "$O/editors/sdkjs/common/libfont/engine/fonts.wasm" \
        "$O/editors/sdkjs/common/libfont/engine/fonts.js" \
        "$O/editors/sdkjs/common/zlib/engine/zlib_ie.js" \
        "$O/editors/sdkjs/common/zlib/engine/zlib.wasm" \
        "$O/editors/sdkjs/common/zlib/engine/zlib.js" \
        "$O/editors/sdkjs/common/hash/hash/engine_ie.js" \
        "$O/editors/sdkjs/common/hash/hash/engine.wasm" \
        "$O/editors/sdkjs/common/hash/hash/engine.js"
    rmdir "$O/editors/sdkjs/common/zlib/engine" "$O/editors/sdkjs/common/zlib" "$O/editors/sdkjs/common/hash/hash" "$O/editors/sdkjs/common/hash" 2>/dev/null || true
}
if [[ "$1" == "--prune" ]]; then prune "$2"; du -sh "${2:-Engine}"; exit 0; fi
W=$(mktemp -d); trap 'hdiutil detach -quiet "$W/mnt" 2>/dev/null || true; rm -rf "$W"' EXIT
D=${1:-$W/oo.dmg}; [ -f "$D" ] || curl -fsSL -o "$D" "https://github.com/ONLYOFFICE/DesktopEditors/releases/download/v$V/ONLYOFFICE-arm.dmg"
mkdir "$W/mnt"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$W/mnt" "$D"; A="$W/mnt/ONLYOFFICE.app"
# Only the publisher's own signed build is accepted
codesign --verify --strict -R="anchor apple generic and certificate leaf[subject.OU] = \"$TEAM\"" "$A"
R="$A/Contents/Resources"; O=Engine; rm -rf $O; mkdir -p $O/fonts $O/editors/sdkjs/common $O/editors/web-apps/vendor
cp -R "$R/converter" $O/; rm -rf $O/converter/empty
for d in word cell slide; do mkdir $O/editors/sdkjs/$d; cp "$R/editors/sdkjs/$d/"*.js $O/editors/sdkjs/$d/; done
for d in Native libfont zlib hash Charts Drawings; do cp -R "$R/editors/sdkjs/common/$d" $O/editors/sdkjs/common/; done
cp -R "$R/editors/web-apps/vendor/xregexp" $O/editors/web-apps/vendor/
prune "$O"
find "$A" \( -iname "carlito*.ttf" -o -iname "caladea*.ttf" -o -iname "opensans*.ttf" -o -iname "opens___.ttf" -o -name "ASC.ttf" \) -exec cp {} $O/fonts/ \;
curl -fsSL -o $O/LICENSE.txt https://www.gnu.org/licenses/agpl-3.0.txt
clang++ -std=c++17 -O1 -arch arm64 -mmacosx-version-min=26.0 office/fonts.cpp -F$O/converter -framework graphics -framework kernel -framework UnicodeConverter -Wl,-rpath,@executable_path -o $O/converter/fonts
xattr -cr $O; du -sh $O
