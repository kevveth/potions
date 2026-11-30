#!/bin/sh
# Saves a PNG of each window the running Potions app has open (the popover while
# it's open, the floating window), so an agent can see the real app. Menus and the
# menu-bar item can't be captured; ask the owner to look at those.
# Needs Screen Recording permission for the app running this script (System
# Settings > Privacy & Security > Screen Recording).
# Usage: scripts/capture-windows.sh [output folder, default build/captures]
set -eu
cd "$(dirname "$0")/.."
out="${1:-build/captures}"
mkdir -p "$out" build
pid=$(pgrep -x Potions | head -1) || { echo "error: Potions isn't running" >&2; exit 1; }
swiftc -module-cache-path build/ModuleCache scripts/capture-windows/main.swift -o build/capture-windows
windows=$(build/capture-windows "$pid")
[ -n "$windows" ] || { echo "error: Potions has no window open (open the popover or Keep on screen)" >&2; exit 1; }
for window in $windows; do
    if ! screencapture -o -x -l "$window" "$out/window-$window.png" 2>/dev/null; then
        echo "error: couldn't capture window $window. Grant Screen Recording to the app running this script." >&2
        exit 1
    fi
    echo "$out/window-$window.png"
done
