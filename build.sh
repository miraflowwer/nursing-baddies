#!/bin/zsh
# Builds the app next to its sources
set -e
cd "${0:h}"; A="Nursing Baddies.app"
# Code first: if it does not compile, the last working app stays whole
TDIR=$(mktemp -d); N="$TDIR/NursingBaddies"; OBJ="$TDIR/NursingBaddies.o"
trap 'rm -rf "$TDIR"' EXIT
SRCS=(NursingBaddies/**/*.swift)
swiftc -parse-as-library -O -whole-module-optimization -g -target arm64-apple-macosx26.0 -module-name NursingBaddies -emit-object "${SRCS[@]}" -o "$OBJ"
swiftc -parse-as-library -O -g -target arm64-apple-macosx26.0 -Xlinker -dead_strip -Xlinker -dead_strip_dylibs "$OBJ" -o "$N"
# Keep symbols next to the app for crash reports, never inside the bundle
rm -rf NursingBaddies.dSYM
dsymutil "$N" -o NursingBaddies.dSYM
strip -x "$N"
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
rm -rf "$A/Contents/Resources/Recognizer"
[ -f work.json ] || echo "note: no work.json, the planner will start empty"
rm -f "$A/Contents/Resources/work.json"; [ -f work.json ] && cp work.json "$A/Contents/Resources/"
cp NursingBaddies/Resources/Bow.icns office/Credits.html "$A/Contents/Resources/"
# The document converter, taken from ONLYOFFICE by office/get.sh
[ -d Engine ] || office/get.sh || exit 1
rsync -a --delete Engine "$A/Contents/Resources/"
# The app's own accent is a neutral gray, so nothing in the system controls turns blue
xcrun actool NursingBaddies/Resources/Assets.xcassets NursingBaddies/Resources/AppIcon.icon --app-icon AppIcon --compile "$A/Contents/Resources" --platform macosx --minimum-deployment-target 26.0 --accent-color AccentColor --output-partial-info-plist /dev/null >/dev/null
cat > "$A/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.nursingbaddies</string><key>CFBundleName</key><string>Nursing Baddies</string><key>CFBundleExecutable</key><string>NursingBaddies</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleVersion</key><string>1</string><key>LSMinimumSystemVersion</key><string>26.0</string><key>CFBundleIconName</key><string>AppIcon</string><key>CFBundleIconFile</key><string>AppIcon</string><key>NSAccentColorName</key><string>AccentColor</string><key>NSHighResolutionCapable</key><true/><key>NSMicrophoneUsageDescription</key><string>Nursing Baddies listens when you click the microphone and writes down what is due. What you say stays on this Mac and is not kept as sound.</string><key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/></dict></dict></plist>
P
# An icon on the app file blocks signing, so it goes and comes back at once. If the Dock looks in between, it keeps showing a white tile.
rm -f "$A/Icon"$'\r'; xattr -cr "$A"
mv -f "$N" "$A/Contents/MacOS/NursingBaddies"
codesign -s - -f "$A" 2>/dev/null
codesign --verify --deep --strict "$A"
osascript -l JavaScript -e 'ObjC.import("AppKit"); function run(a) { return $.NSWorkspace.sharedWorkspace.setIconForFileOptions($.NSImage.alloc.initWithContentsOfFile(a[0]), a[1], 0) }' "$PWD/NursingBaddies/Resources/Bow.icns" "$PWD/$A" >/dev/null
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$PWD/$A"
