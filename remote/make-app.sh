#!/bin/zsh
# Builds "out/Mesmer.app" from the Blood source. With MESMER_SIGN set to a certificate's name, it's signed for others to use.
set -e
cd "${0:A:h}"
A="$PWD/out/Mesmer.app"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
V=$(./stamp.sh "$T")
rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" "$T/Mesmer.iconset"
(cd "$T" && blood build viewer.main --release -o "$A/Contents/MacOS/viewer" && blood build icon.main --release -o draw-icon && ./draw-icon Mesmer.iconset)
iconutil -c icns "$T/Mesmer.iconset" -o "$A/Contents/Resources/Mesmer.icns"
cp viewer/Info.plist "$A/Contents/Info.plist"
# "0.6.0 (12, a1b2c3d)" is version 0.6.0, build 12
plutil -replace CFBundleShortVersionString -string "${V%% *}" "$A/Contents/Info.plist"
plutil -replace CFBundleVersion -string "${${V#*\(}%%,*}" "$A/Contents/Info.plist"
if [[ -n "$MESMER_SIGN" ]]; then codesign --force --options runtime --timestamp --sign "$MESMER_SIGN" "$A"; else codesign --force --sign - "$A"; fi
echo "Built $A, version $V"
