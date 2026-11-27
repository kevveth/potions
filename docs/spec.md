# Potions — design spec

A macOS menu-bar app that shows how much of Claude's and Codex's usage limits remain, drawn as animated potion bottles. Terms in **bold** are defined in [GLOSSARY.md](../GLOSSARY.md).

Status: design agreed 2026-11-27. Nothing built yet.

## Decisions

| Area | Decision |
|---|---|
| Form | Native SwiftUI menu-bar app (`MenuBarExtra`, window style). macOS 14 Sonoma or later. |
| Potions | Four: Claude 5h, Claude 7d, Codex 5h, Codex 7d. The 5h Potions are large and in front; the 7d ones are smaller. |
| Fill | The liquid height is the **Level** (what's left = `100 − used percent`). |
| Menu bar | Two tiny 5h Potions (Claude, Codex), coloured, not template images. |
| Colours | Claude: amber, turning red when **Low** (Level below 20%). Codex: teal, turning violet when Low. The 7d Potions use their Tool's colours. |
| Drawing | 2D SwiftUI: bottle shape, liquid clipped inside it, a waving surface (`TimelineView` + `Canvas`), rising bubbles, a glass highlight. Keep the Potion drawing behind one view so a 3D version could replace it later. No Spline (its Apple export needs a paid plan). |
| Animation | When a new **Reading** arrives, the liquid springs to the new Level. At **Refill** (the Window's reset time passes) it pours back to full, even without a new Reading. Between Readings it holds still: no estimating. |
| Popover text | Per Potion: the Level as a percentage, "refills in 2h 14m", and "as of 40m ago" only when the Reading is **Stale**. |
| Stale | A Reading older than 30 minutes is Stale, and its Potions dim. |
| Missing data | A Tool with no Reading is hidden. If neither Tool has one (and **Demo mode** is off), the menu bar shows one empty outline, and the popover shows setup steps. |
| History | Keep only each Tool's latest Reading. |
| Demo mode | A toggle that drives the Potions with made-up Readings that drain and refill. Used for building, previews, screenshots and sharing. |
| Launch at login | A toggle in the popover (`SMAppService.mainApp`), off until the user turns it on. |
| Sandbox | On. On first launch the user grants `~/.claude` and `~/.codex` through a folder picker. The app keeps read-only security-scoped bookmarks to them. |
| Privacy | Local only: no network, no account. The app reads its two granted folders and nothing else. |
| Sharing | Planned for later (notarized download, which needs an Apple Developer account). Not the Mac App Store. |

## Data sources

### Claude: status line script

Claude Code passes JSON to a custom status line script after each reply. For Pro, Max and Ultra subscribers it includes the following (only after the first reply in a session, and either Window may be absent):

```json
"rate_limits": {
  "five_hour": { "used_percentage": 23.5, "resets_at": 1738425600 },
  "seven_day": { "used_percentage": 41.2, "resets_at": 1738857600 }
}
```

`resets_at` is Unix epoch seconds. Source: <https://code.claude.com/docs/en/statusline>.

[`scripts/claude-statusline.sh`](../scripts/claude-statusline.sh) runs on each update. It:
1. reads the JSON from stdin;
2. if `rate_limits` is present, atomically writes `~/.claude/potions/claude-reading.json` (owner-only permissions) containing `taken_at` (epoch seconds) and the `five_hour` / `seven_day` objects as given. If it's absent, it leaves the previous Reading alone;
3. prints `🧪 5h 62% · 7d 80% left` (Levels, rounded).

The user sets it up by hand (see [README](../README.md)). A one-click installer is deferred.

The Claude desktop app runs the status line command in the background without displaying it. That was observed on 2026-11-27: a status line cache file was written at the exact minute only a desktop session was active. Claude Code runs only one status line command, so a user with an existing one either replaces it or calls this script from theirs.

### Codex: session logs

Codex writes `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl`. This includes runs started from Claude Code's Codex plugin, which have `originator: "Claude Code"`. Lines with `type: "event_msg"` and `payload.type: "token_count"` carry:

```json
"rate_limits": {
  "limit_id": "codex",
  "primary":   { "used_percent": 12.0, "window_minutes": 300,   "resets_at": 1764200000 },
  "secondary": { "used_percent": 40.0, "window_minutes": 10080, "resets_at": 1764700000 },
  "plan_type": "…"
}
```

- Map Windows by `window_minutes` (300 → 5h, 10080 → 7d), not by `primary`/`secondary`.
- The latest Reading is the `token_count` line with the newest top-level `timestamp`, across recent files. Several sessions can run at once, so file order isn't enough.
- Scan only the last couple of days of folders, and read each file from the end.
- These formats aren't official APIs. Keep each parser in one small function with fixture tests, so an update is a one-file fix.

## Architecture sketch

```
PotionsApp (MenuBarExtra)
├── ReadingStore (@Observable)    latest Reading per Tool, demo toggle, clock
│   ├── ClaudeReadingSource       reads ~/.claude/potions/claude-reading.json
│   ├── CodexReadingSource        scans ~/.codex/sessions for the newest token_count
│   └── DemoReadingSource         made-up draining and refilling Readings
├── FolderAccess                  folder picker + security-scoped bookmarks
├── MenuBarLabel                  two tiny 5h Potions rendered to an NSImage
└── PopoverView
    ├── PotionView (×4)           bottle, liquid, wave, bubbles, Low colour, dimming
    ├── details text              %, refill countdown, Stale age
    ├── SetupView                 shown when no Tool has a Reading
    └── settings row              demo mode, launch at login, quit
```

- **Refreshing:** poll the sources every 15 seconds. That's simpler than file watching and cheap, because only the newest files are read. A 1-second tick (or `TimelineView`) drives Refill and Stale from `resets_at` and `taken_at`.
- **Derived state is pure:** Level, Low, Refill and Stale come from a Reading plus the current time, through plain functions that take an injected clock, so they're easy to unit-test.
- **Menu-bar risk to spike first:** `MenuBarExtra` labels don't animate like normal views. Render the two tiny Potions with `ImageRenderer` into a non-template `NSImage`, and update it when a Level changes. The flowing animation is for the popover.

## Testing

- Unit tests for both parsers, using synthetic fixture lines in the test target (never copied from real logs).
- Unit tests for Level, Low, Refill, Stale and Tool hiding, with an injected clock.
- SwiftUI previews and manual checks use Demo mode.

## Build slices

1. **Skeleton:** Xcode project, menu-bar app, sandbox entitlements, Demo mode feeding static Potions.
2. **PotionView:** wave, bubbles, spring to a new Level, Low colours, Refill pour, Stale dimming.
3. **Menu-bar label:** two tiny Potions rendered to an image.
4. **Codex source:** folder grant plus parser, with fixture tests.
5. **Claude source:** status line file reader, with fixture tests. The script is already in `scripts/`.
6. **Popover polish:** details text, Tool hiding, empty state and SetupView, launch-at-login toggle.
7. **README:** setup, folder grants, status line setup, what's stored locally.

## Deferred

- A one-click status line installer.
- A Reading history, for pace and trends.
- Notarized distribution (needs an Apple Developer account, $99/year).
- A 3D Potion (RealityKit with a Blender model).
