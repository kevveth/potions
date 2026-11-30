#!/bin/sh
# Draws the popover and menu-bar views to PNGs in light and dark.
# Usage: scripts/render-views.sh [output folder, default build/renders]
set -eu
cd "$(dirname "$0")/.."
out="${1:-build/renders}"
mkdir -p "$out" build
# Every app source except PotionsApp.swift, whose @main would clash with the script's.
sources=$(find Potions -name '*.swift' ! -name PotionsApp.swift)
# -module-cache-path keeps swiftc's module cache inside build/.
# shellcheck disable=SC2086
swiftc -swift-version 6 -target "$(uname -m)-apple-macos14.0" \
    -module-cache-path build/ModuleCache $sources PotionsTests/FakeProcessRunner.swift scripts/render-views/main.swift -o build/render-views
build/render-views "$out"
