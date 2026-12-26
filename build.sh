#!/bin/zsh
# Builds build/ScreenGrab.app. Signs with your Apple Development identity when there is
# one, so macOS remembers the screen permission between builds; otherwise signs ad hoc.
set -euo pipefail
cd "${0:A:h}"
APP=build/ScreenGrab.app
rm -rf build && mkdir -p $APP/Contents/{MacOS,Resources} build/AppIcon.iconset
swiftc -O -swift-version 6 -target $(uname -m)-apple-macosx15.0 Sources/*.swift -o $APP/Contents/MacOS/ScreenGrab
cp Info.plist $APP/Contents/
swift tools/icon.swift build/icon.png
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o $APP/Contents/Resources/AppIcon.icns
rm -rf build/AppIcon.iconset build/icon.png
ID=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --options runtime --sign "${ID:--}" $APP
codesign --verify --strict $APP && echo "Built $PWD/$APP"
