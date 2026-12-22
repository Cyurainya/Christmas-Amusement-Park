#!/bin/zsh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
swift build --scratch-path .build/scratch --cache-path .build/cache --manifest-cache local
BIN=".build/scratch/$(uname -m)-apple-macosx/debug"
APP="$ROOT/ChristmasPlayground.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/ChristmasPlayground" "$APP/Contents/MacOS/ChristmasPlayground.new"
mv -f "$APP/Contents/MacOS/ChristmasPlayground.new" "$APP/Contents/MacOS/ChristmasPlayground"
cp Info.plist "$APP/Contents/Info.plist"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
BUNDLE=ChristmasPlayground_ChristmasPlaygroundApp.bundle
mkdir -p "$APP/Contents/Resources/$BUNDLE/Layers"
cp -R "$BIN/$BUNDLE/Layers/" "$APP/Contents/Resources/$BUNDLE/Layers/"
mkdir -p "$APP/Contents/Resources/$BUNDLE/Audio"
cp -R "$BIN/$BUNDLE/Audio/" "$APP/Contents/Resources/$BUNDLE/Audio/"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"
