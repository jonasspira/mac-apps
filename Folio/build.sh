#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
app="build/Folio.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset
echo '[██░░░░░░░░] Compiling Folio'
swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-macosx14.0 Sources/*.swift -o "$app/Contents/MacOS/Folio"
echo '[██████░░░░] Drawing the icon'
swift scripts/Icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/Info.plist"
echo '[████████░░] Signing and checking the app'
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo '[██████████] Built build/Folio.app'
