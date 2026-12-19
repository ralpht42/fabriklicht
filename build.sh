#!/bin/zsh
set -eu
cd "${0:A:h}"
out=build/Fabriklicht.app
version=$(plutil -extract version raw mod/info.json)
name=fabriklicht_$version
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources" "build/$name"
cp app/Info.plist "$out/Contents/"
cp app/Fabriklicht.icns "$out/Contents/Resources/"
tools=/Library/Developer/CommandLineTools
"$tools/usr/bin/clang" -isysroot "$tools/SDKs/MacOSX.sdk" -fobjc-arc -framework Cocoa -framework IOKit -framework ScreenCaptureKit -framework CoreGraphics app/Licht.m -o "$out/Contents/MacOS/Fabriklicht"
cp mod/{info.json,control.lua} "build/$name/"
(cd build && zip -q "$name.zip" "$name/info.json" "$name/control.lua")
if [[ "${1:-}" == --sign ]]; then
  zsh signieren.sh "$out"
else
  codesign --force --sign - "$out"
fi
