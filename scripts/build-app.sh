#!/usr/bin/env bash
# Builds build/OrcaPet.app (release, ad-hoc signed).
# Usage: scripts/build-app.sh [--install]   --install also copies it to /Applications.
set -euo pipefail

cd "$(dirname "$0")/.."
swift build -c release --product OrcaPet
bin_dir="$(swift build -c release --show-bin-path)"

app="build/OrcaPet.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/OrcaPet" "$app/Contents/MacOS/OrcaPet"
cp Resources/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
  # Quit a running copy first so the new one can replace it.
  pkill -x OrcaPet 2>/dev/null || true
  rm -rf /Applications/OrcaPet.app
  cp -R "$app" /Applications/
  echo "Installed /Applications/OrcaPet.app"
  open /Applications/OrcaPet.app
fi
