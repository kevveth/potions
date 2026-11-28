#!/bin/sh
# Every automated check: the lint rules below, then the full test suite. CI runs this.
# Usage: scripts/check.sh
set -eu
cd "$(dirname "$0")/.."

# Locale.current, Calendar.current and TimeZone.current are frozen at first use, so
# a menu-bar app that runs for days would keep an old time zone or 12h/24h style.
if grep -rnE '\b(Locale|Calendar|TimeZone)\.current\b|(Locale|Calendar|TimeZone) = \.current\b' Potions; then
    echo "error: use .autoupdatingCurrent instead of .current (lines above)" >&2
    exit 1
fi

xcodebuild -project Potions.xcodeproj -scheme Potions -destination 'platform=macOS' \
    -derivedDataPath build test
