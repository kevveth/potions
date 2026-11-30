#!/bin/sh
# Installs the newest GitHub release of Potions over the copy in /Applications,
# quitting and relaunching it. Does nothing if that version is already installed.
# Needs the gh CLI, signed in. The app itself never checks for updates.
# Usage: scripts/install-latest.sh
set -eu
repo=kevveth/potions
app=/Applications/Potions.app

tag=$(gh release view -R "$repo" --json tagName -q .tagName)
latest=${tag#v}
installed=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist" 2>/dev/null || echo none)
if [ "$installed" = "$latest" ]; then
    echo "Potions $latest is already installed."
    exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
gh release download "$tag" -R "$repo" -p 'Potions-*.zip' -D "$work"
ditto -x -k "$work"/Potions-*.zip "$work/unzipped"
new="$work/unzipped/Potions.app"
codesign --verify --strict "$new"

# Quit the running copy and wait for it to exit before replacing it.
if pkill -x Potions; then
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x Potions >/dev/null || break
        sleep 0.5
    done
fi
rm -rf "$app"
ditto "$new" "$app"
open "$app"
echo "Installed Potions $latest (was $installed)."
