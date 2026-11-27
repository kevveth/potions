#!/bin/bash
# Claude Code status line for Potions.
# Reads the status line JSON from stdin, saves the latest Reading for the
# Potions app, and prints the Levels left. See docs/spec.md.
set -u

input=$(cat)
reading_dir="${POTIONS_READING_DIR:-$HOME/.claude/potions}"

if ! command -v jq >/dev/null 2>&1; then
  echo "🧪 install jq for Potions"
  exit 0
fi

# Save a Reading only when Claude sent at least one Window.
if printf '%s' "$input" | jq -e '.rate_limits | (.five_hour // .seven_day)' >/dev/null 2>&1; then
  umask 077
  if mkdir -p "$reading_dir" && tmp=$(mktemp "$reading_dir/.claude-reading.XXXXXX"); then
    if printf '%s' "$input" \
      | jq -c --argjson now "$(date +%s)" '{taken_at: $now} + (.rate_limits | {five_hour, seven_day})' > "$tmp"; then
      mv -f "$tmp" "$reading_dir/claude-reading.json"
    else
      rm -f "$tmp"
    fi
  fi
fi

printf '%s' "$input" | jq -r '
  (.rate_limits // {}) as $r
  | [ (if $r.five_hour then "5h \(100 - $r.five_hour.used_percentage | round)%" else empty end),
      (if $r.seven_day then "7d \(100 - $r.seven_day.used_percentage | round)%" else empty end) ]
  | if length > 0 then "🧪 " + join(" · ") + " left" else "🧪 waiting for first reply" end
' 2>/dev/null || echo "🧪"
