#!/bin/sh
# Films the floating window's Potions being thrown, tapped, emptied and refilled, as
# docs/images/throw-light.gif and throw-dark.gif, and as build/throw-*.mp4 for posting.
# Nothing shows on screen. Needs ffmpeg.
# Usage: scripts/record-throw.sh
set -eu
cd "$(dirname "$0")/.."
command -v ffmpeg >/dev/null || { echo "error: needs ffmpeg" >&2; exit 1; }
frames=build/throw-frames
rm -rf "$frames"
mkdir -p "$frames" build
# Every app source except PotionsApp.swift, whose @main would clash with the script's.
sources=$(find Potions -name '*.swift' ! -name PotionsApp.swift)
# shellcheck disable=SC2086
swiftc -O -swift-version 6 -target "$(uname -m)-apple-macos14.0" \
    -module-cache-path build/ModuleCache $sources scripts/record-throw/main.swift -o build/record-throw
build/record-throw "$frames"
# Keeps the light background pure white, which the palette would otherwise make off-white.
white="lutrgb=r='if(gte(val,250),255,val)':g='if(gte(val,250),255,val)':b='if(gte(val,250),255,val)'"
for look in light dark; do
    ffmpeg -loglevel error -y -framerate 20 -i "$frames/$look-%04d.png" \
        -vf "scale=840:-1:flags=lanczos,$white,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
        "docs/images/throw-$look.gif"
    ffmpeg -loglevel error -y -framerate 20 -i "$frames/$look-%04d.png" \
        -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart "build/throw-$look.mp4"
    echo "docs/images/throw-$look.gif build/throw-$look.mp4"
done
