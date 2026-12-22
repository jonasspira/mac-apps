#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

app="build/Folio.app"
echo '[██░░░░░░░░] Checking Folio.app'
codesign --verify --deep --strict "$app"
stage=$(mktemp -d "${TMPDIR:-/tmp}/Folio.XXXXXXXX")
mkdir "$stage/installer"
ditto "$app" "$stage/installer/Folio.app"
ln -s /Applications "$stage/installer/Applications"

echo '[█████░░░░░] Creating the disk image'
hdiutil create -quiet -volname Folio -fs HFS+ -format UDZO \
    -srcfolder "$stage/installer" "$stage/Folio.dmg"
echo '[████████░░] Verifying the disk image'
hdiutil verify -quiet "$stage/Folio.dmg"
mv "$stage/Folio.dmg" build/Folio.dmg
echo '[██████████] Built build/Folio.dmg'
