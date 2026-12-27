#!/bin/bash
# Builds build/Beerbot.app. Set BEERBOT_SIGN_ID to a signing identity so that
# macOS remembers permissions between builds. Without it the app is signed ad hoc.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --product Beerbot
app=build/Beerbot.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/Beerbot" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
[ -d Resources/Clips ] && cp -R Resources/Clips "$app/Contents/Resources/"
codesign --force --sign "${BEERBOT_SIGN_ID:--}" "$app"
echo "Built $app"
