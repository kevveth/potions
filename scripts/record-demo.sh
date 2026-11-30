#!/bin/sh
# Records the popover in Demo mode as docs/images/demo-light.gif and demo-dark.gif.
# Takes about 15 seconds, with a small window on screen. Needs ffmpeg.
# Usage: scripts/record-demo.sh
set -eu
cd "$(dirname "$0")/.."
command -v ffmpeg >/dev/null || { echo "error: needs ffmpeg" >&2; exit 1; }
frames=build/demo-frames
rm -rf "$frames"
mkdir -p "$frames" build
# Every app source except PotionsApp.swift, whose @main would clash with the script's.
sources=$(find Potions -name '*.swift' ! -name PotionsApp.swift)
# shellcheck disable=SC2086
swiftc -swift-version 6 -target "$(uname -m)-apple-macos14.0" \
    -module-cache-path build/ModuleCache $sources scripts/record-demo/main.swift -o build/record-demo
build/record-demo "$frames"
for look in light dark; do
    ffmpeg -loglevel error -y -framerate 15 -i "$frames/$look-%04d.png" \
        -vf "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=none" \
        "docs/images/demo-$look.gif"
    echo "docs/images/demo-$look.gif"
done
