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

# A hand-rolled yield loop can hang the suite or flake under load, so every test
# wait goes through PotionsTests/Waiting.swift, which gives each one a limit.
if grep -rn 'Task\.yield()' PotionsTests --exclude=Waiting.swift; then
    echo "error: wait with waitUntil or letOtherTasksRun from PotionsTests/Waiting.swift (lines above)" >&2
    exit 1
fi

# The full log goes to build/test.log. Only failures and the result are printed.
mkdir -p build
status=0
xcodebuild -project Potions.xcodeproj -scheme Potions -destination 'platform=macOS' \
    -derivedDataPath build test > build/test.log 2>&1 || status=$?
if [ "$status" -ne 0 ]; then
    # The test host and xcodebuild log harmless linkd and simulator errors.
    grep -E 'error:|✘|\*\* (BUILD|TEST) FAILED \*\*' build/test.log \
        | grep -v -e 'com.apple.linkd' -e 'iOSSimulator' >&2 || true
    echo "error: xcodebuild exited $status (full log: build/test.log)" >&2
    exit "$status"
fi

# The suite takes about a second. A much slower run means a test is spinning or
# really sleeping, which the fakes are there to prevent.
limit=8
seconds=$(sed -n 's/.*Test run with .* passed after \([0-9.]*\) seconds.*/\1/p' build/test.log | tail -1)
if [ -z "$seconds" ]; then
    echo "error: no \"Test run with … passed after … seconds\" line in build/test.log" >&2
    exit 1
fi
if awk -v s="$seconds" -v limit="$limit" 'BEGIN { exit !(s > limit) }'; then
    echo "error: the tests took ${seconds}s, over the ${limit}s limit" >&2
    exit 1
fi
grep 'Test run with' build/test.log | tail -1
