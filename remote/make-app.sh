#!/bin/zsh
# Builds "out/Mesmer.app" from the Blood source. Run it in this folder.
set -e
A="out/Mesmer.app"
rm -rf "$A"; mkdir -p "$A/Contents/MacOS"
blood build viewer.main --release -o "$A/Contents/MacOS/viewer"
cp viewer/Info.plist "$A/Contents/Info.plist"
codesign --force --sign - "$A"
echo "Built $A"
