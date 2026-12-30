# Potions — design spec

A macOS menu-bar app that shows how much of Claude's and Codex's usage limits remain, drawn as animated potion bottles. Terms in **bold** are defined in [GLOSSARY.md](../GLOSSARY.md).

Status: design agreed 2026-11-27; data sources revised 2026-11-28. Demo mode (#2), animated Potions (#5), and live Claude (#3) and Codex (#6) Readings are built.

## Decisions

| Area | Decision |
|---|---|
| Form | Native SwiftUI menu-bar app (`MenuBarExtra`, window style). macOS 14 Sonoma or later. |
| Potions | Four: Claude 5h, Claude 7d, Codex 5h, Codex 7d. Side by side at one scale: the 5h Potions are wide and round-bellied, the 7d ones taller in proportion and narrower. |
| Fill | The liquid height is the **Level** (what's left = `100 − used percent`). |
| Menu bar | One tiny Potion per Tool (Claude, Codex), coloured, not template images. Each shows whichever of its Tool's Windows has the lowest Level, because that one stops the user first; a tie shows the 5h one. Some plans have only a 7d Window (ChatGPT Pro, checked 2026-12-30), so a Tool with any Window is shown. VoiceOver says which Window it is. The popover's Potions always show their own Window. |
| Colours | Each Tool's Potions use one of six presets: Amber, Teal, Rose, Green, Blue or Violet. Claude starts Amber and Codex Green. When they're **Low** (Level below 20%), Potions of every preset turn the same red. Both Tools may pick the same preset. The choice applies to the popover's 5h and 7d Potions and the menu bar, and is remembered between launches. |
| Style | How the bottles look: Low poly (cut from flat faces, with a faceted stopper, the default) or Smooth (round blown glass with a gold ring and a cork). Each style has its own 5h and 7d bottle. One choice covers every Potion, in the popover and the menu bar, and is remembered between launches. More styles may follow. |
| Effects | What moves inside the popover's Potions. Low poly offers Aurora (curtains of light, the default), Orbs (small lights circling) and Crystal (glinting triangles). Smooth offers Bubbles (the default), Aurora and Orbs. One choice covers every Potion, and each style remembers its own between launches. No pictures inside the liquid. |
| Drawing | The popover's Potions are 3D: glass bottles, ray-marched in one Metal shader per style (`PotionShader` holds what they share) behind `PotionView`. The shaders are compiled when the app launches, so building needs no Metal toolchain. `PotionShape` holds each bottle's measurements that the motion needs, which must match the shader's. The menu bar, and Macs without Metal, get `FlatPotionView`: the style's 5h bottle as one flat colour with no outline, paler above the liquid and grey when empty, so it reads at a glance. Potions move only while the popover or the floating window is visible, and never with Reduce Motion on. |
| Animation | When a new **Reading** arrives, the liquid springs to the new Level. At **Refill** (the Window's reset time passes) it pours back to full, even without a new Reading. Between Readings it holds still: no estimating. An empty Potion's stopper pops off and lands beside it, in about a second. After the Refill has poured in, it hops back. A Low Potion glows slowly; its stopper stays still, because a movement that repeats is distracting. Tapping or dragging a Potion sloshes it. In the floating window, a drag carries the window and every Potion swings. |
| Refresh | Ask both Tools for a Reading every 5 minutes, and again when the popover or the floating window opens (at most once a minute). At most one check per Tool runs at a time. Live checks pause in Demo mode, and a result that arrives after a switch to or from Demo mode, or after a CLI path change, is discarded. |
| Display updates | Recompute what's shown every minute and when the Mac wakes, so Refill and Stale appear without waiting for a new Reading. In Demo mode, every 2 seconds instead. |
| Settings | One gear button in the popover's bottom-right corner opens a native menu: Appearance, Style and Effect (submenus), Colours (a submenu per Tool, each preset with a swatch), Keep on screen, Demo mode, Launch at login, Show Claude and Show Codex (both on by default, remembered between launches), Choose Claude CLI…, Choose Codex CLI…, then Quit after a divider. ⌘Q still quits. The popover itself shows only the Potions, or the setup screen. Keep on screen is a checkmarked item that opens and closes the floating window. |
| Floating window | Just the Potions, a little smaller than in the popover, with no frame, background or text. Pointing at a Potion shows its Level beneath it ("42%"). It stays above other windows on every Space, never takes the keyboard, and starts in the bottom-right corner of the screen. Dragging any Potion carries them all, and they swing and slosh with the movement; tapping one sloshes it. Let go while moving fast, they glide on, bounce softly off the screen's edges and stop within a couple of seconds; pressing one catches them. With Reduce Motion on, they stay where they're let go. While the pointer is away, the effects slow to a stop, and they start again when it comes within 60 points. A new Level still moves the liquid, and a Low Potion rests where its glow is bright. A right-click offers Take off screen and Quit. Its position is remembered, and it reopens at launch if it was open at quit. With nothing to show, it says so in a few words, so it's never open and invisible. There is at most one. |
| Appearance | System / Light / Dark, in the settings menu, remembered between launches. It changes only the popover and the floating window: macOS draws the menu bar. |
| Popover text | Per Potion: the Level as a percentage ("42% left"), then the Window and the Refill's clock time ("5h · refills 3:40 PM" when it's today, "5h · refills Tue 3:00 AM" on another day, in the Mac's 12h or 24h style, rounded to the nearest minute), and "as of 40m ago" only when the Reading is **Stale**. Hovering shows the time until the Refill: "refills in 2h 40m", rounded up to the minute. A full Potion with no reset time ahead (its Refill has passed, or no Window is running) shows just the Window, and its hover reads "full". VoiceOver reads the popover's text plus the time until the Refill, such as "42% left, refills 3:40 PM, in 2h 40m, as of 40m ago" ("100% left, full" for a full Potion). The Stale age stays relative, because it says how far to trust the Level. |
| Stale | A Reading older than 30 minutes is Stale (for example, the checks keep failing or the Mac is offline), and its Potions dim. |
| Missing data | A Tool the user turned off with its Show item is hidden, and its CLI isn't run at all, in Demo mode too. If every Tool is turned off, the popover's setup screen says "Choose what to show" with a Show button for each. Otherwise a Tool is hidden only on clear evidence: its CLI isn't found or can't run, it reports not being signed in, or it reports no plan limits (Claude's `rate_limits_available` is false). A timeout, crash, empty or unrecognised reply keeps the previous Reading instead. If neither Tool has a Reading (and **Demo mode** is off), the menu bar shows one empty Potion, and the popover shows the setup screen: "Checking your limits…" during the first check, then each Tool's problem (CLI missing, can't open the CLI, signed out, no usage limits, or check failed), with Choose CLI…, Retry (⌘R) and Try Demo mode. |
| History | Keep only each Tool's latest Reading, in memory. |
| Demo mode | A toggle that drives the Potions with made-up Readings that drain and refill. Used for building, previews, screenshots and sharing. |
| Launch at login | A checkmarked item in the settings menu (`SMAppService.mainApp`), off until the user turns it on. The toggle shows `SMAppService.mainApp.status` each time, rather than a saved copy, so it stays right when the user changes it in System Settings. Registration errors and "needs approval" are shown as a line in the menu under it. |
| Sandbox | Off. The app runs the user's own `claude` and `codex` CLIs, which need the user's logins and their own folders; a sandboxed app can't do that. |
| Privacy | The app makes no network requests and handles no credentials itself. It only runs the two CLIs, which contact their own services with their own logins. |
| Sharing | Free and open source under the MIT License, on GitHub. Pushing a `v*` tag makes GitHub Actions build a universal, ad-hoc-signed app and attach it as a zip to a GitHub Release; people allow it once with Open Anyway. The app doesn't check for updates (no network requests). A notarized download comes later (needs an Apple Developer account). Not the Mac App Store. |

## Data sources

Both Readings come straight from each Tool's account, so they include usage on other devices. Neither request runs a model or uses tokens: verified 2026-11-28 (Claude reported 0 turns, 0 tokens and $0, and repeated checks left the percentages unchanged).

### Claude: `get_usage` control request

Run the user's `claude` CLI in stream-JSON mode and send one control request on stdin:

```bash
claude -p --input-format stream-json --output-format stream-json --verbose --no-session-persistence --setting-sources project,local
```

Run it with an empty folder as the working directory (for example, one inside the app's caches folder), so there are no project or local settings to load.

```json
{"type":"control_request","request_id":"u1","request":{"subtype":"get_usage","skip_behaviors":true}}
```

Read stdout lines until the `control_response` with `request_id` `u1`, then close stdin. The useful part of `response.response`:

```json
{
  "subscription_type": "pro",
  "rate_limits_available": true,
  "rate_limits": {
    "five_hour": { "utilization": 25, "resets_at": "2030-01-01T05:00:00.123456+00:00" },
    "seven_day": { "utilization": 10, "resets_at": "2030-01-04T17:00:00.654321+00:00" }
  }
}
```

- `utilization` is the percent used; `resets_at` is an ISO 8601 string with fractional seconds.
- When `rate_limits_available` is false (API key or no subscription), hide Claude.
- The `request_id` comes back inside `response`. An error reply (`response.subtype` `"error"`), or an error `result` message, that mentions "Not logged in" or `/login` also hides Claude; any other error keeps the previous Reading.
- A Window that is null, or has a null `resets_at`, has no Window running: nothing has been used since the last one ended (seen 2026-11-28 for the 5h Window after a quiet night). Its Potion shows full. A Window left out of the reply gets no Potion, and a reply with no running Window at all, or with a `resets_at` that can't be read, is unrecognised.
- `--no-session-persistence` keeps checks out of the user's Claude history.
- `--setting-sources project,local` from an empty folder skips the user's settings, so their hooks don't run on every check. Verified 2026-11-28: the user's hooks ran by default and none ran with this flag, and limits still came back. `--bare` isn't an option: it also drops the subscription login, so no limits come back.
- This request is internal to Claude Code, not a documented public interface. It's the request Claude Code's own usage meter uses (`skip_behaviors` exists "for callers that need only the plan rate limits, such as a usage meter"). Keep the parser in one small function with fixture tests.

### Codex: `account/rateLimits/read`

Run `codex -s read-only -a never app-server` and speak newline-delimited JSON-RPC on stdin/stdout ([docs](https://www.codex-docs.com/en/docs/app-server); marked experimental):

1. `{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"potions","version":"…"}}}` and wait for its result.
2. Send the `{"jsonrpc":"2.0","method":"initialized"}` notification, then wait about a second (calling too early can return empty data).
3. `{"jsonrpc":"2.0","id":2,"method":"account/rateLimits/read"}` and read the result.

The useful part of the result:

```json
"rateLimits": {
  "limitId": "codex",
  "primary":   { "usedPercent": 25, "windowDurationMins": 300,   "resetsAt": 1893474000 },
  "secondary": { "usedPercent": 10, "windowDurationMins": 10080, "resetsAt": 1893776400 },
  "planType": "…"
}
```

- Map Windows by `windowDurationMins` (300 → 5h, 10080 → 7d), not by `primary`/`secondary`.
- `resetsAt` is Unix epoch seconds.
- If the result has no `rateLimits` (it can come back empty right after startup), wait a second and ask once more before treating it as a failed check.
- Stop the process after reading. Keeping it running to receive `account/rateLimits/updated` notifications is a possible later improvement.

### Finding the CLIs

Apps launched from Finder don't get the shell's `PATH`. In order of precedence:
1. A path the user chose in the settings menu. Choose Claude CLI… and Choose Codex CLI… open a file picker. Each item shows the chosen path and offers to clear it, and a choice that isn't an executable file is reported, not saved.
2. The usual install locations: `/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`.
3. The user's login shell: `$SHELL -lc 'command -v claude'`. Give up after 5 seconds, and use the last output line only if it's an absolute path.

Accept a path only if it's an executable file. When running a CLI, set its `PATH` to its own folder plus the usual locations (and the login shell's `PATH` if it was looked up). That way an npm-installed CLI, which is a script starting `#!/usr/bin/env node`, can find `node`.

### Rejected alternatives

- **Claude Code status line.** It's official, but the desktop app never runs status line commands. Tested 2026-11-27 in two sessions, including a freshly started one.
- **The `api.anthropic.com/api/oauth/usage` endpoint.** It's undocumented, needs the app to read Claude Code's login from the Keychain, and is reported to rate-limit often.
- **Scraping `/usage` text.** Fragile, and the structured request above gives the same numbers.
- **Codex session logs.** They only update while Codex runs, and are superseded by `account/rateLimits/read`.
- **Depending on [CodexBar](https://github.com/steipete/CodexBar).** It solves the data side, but adds a dependency on another app, and its Claude path reads Keychain credentials.

## Architecture sketch

```
PotionsApp (MenuBarExtra)
├── ReadingStore (@Observable)    latest Reading per Tool, demo toggle, clock, refresh timer
│   ├── ClaudeReadingSource       runs claude, sends get_usage, parses the response
│   ├── CodexReadingSource        runs codex app-server, calls account/rateLimits/read
│   ├── DemoReadingSource         made-up draining and refilling Readings
│   └── ProcessRunner (protocol)  starts a CLI and exchanges JSON lines; faked in tests
├── CLILocator                    finds claude and codex (see above)
├── MenuBarLabel                  one tiny Potion per Tool rendered to an NSImage
├── FloatingPotionsWindow         the window "Keep on screen" opens, showing FloatingPotionsView
└── PopoverView
    ├── PotionView (×4)           3D bottle drawn by PotionRenderer (Metal), moved by PotionMotion
    ├── details text              %, Window and Refill clock time, Stale age
    ├── SetupView                 shown when no Tool has a Reading: checking, each Tool's problem, Choose CLI, Retry, Demo mode
    └── settings menu             appearance, demo mode, launch at login, CLI paths, quit
```

- **Process cleanup:** send the CLI's stderr to the null device, so it can never fill up and block the CLI. Read stdout line by line and match the reply by its request id. Give each check 15 seconds. Whether it succeeds, times out or is cancelled, close stdin, terminate the process if it's still running, and wait for it to exit, so no process is left behind. On failure, keep the previous Reading.
- **One check per Tool:** a check that's already running for a Tool makes new requests for it wait for that result instead of starting another.
- **Derived state is pure:** Level, Low, Refill and Stale come from a Reading plus the current time, through plain functions that take an injected clock, so they're easy to unit-test.
- **Menu-bar risk to spike first (in slice 1):** `MenuBarExtra` labels don't animate like normal views. Render the two tiny Potions with `ImageRenderer` into a non-template `NSImage`. Rebuild it whenever anything visible changes: Level, Low, Stale dimming, or a Tool being hidden. Check that the colours survive on light and dark menu bars. The flowing animation is for the popover only.

## Testing

- One test seam: the `ReadingStore`'s output to the UI. Tests drive it with a fake `ProcessRunner` (scripted CLI replies built from synthetic fixture JSON, never copied from real responses), a fake CLI locator and a controllable clock. They assert each Potion's Level, Low, Stale and refill time, and which Tools are hidden. Parsers and timing logic are covered through that seam, not tested directly.
- Tests never run the real `claude` or `codex`.
- How a Potion moves (`PotionMotion`) is unit-tested, and a test checks that the shaders compile and draw. How the drawing looks isn't unit-tested. SwiftUI previews and manual checks use Demo mode. `scripts/render-views.sh` draws the popover and menu-bar image to PNGs in light and dark, for checking without the menu bar.
- The menu bar's shade follows the wallpaper, not System Settings > Appearance. To check a light menu bar, use a light wallpaper.
- Ask the owner about one manual check at a time, one setting per question, and record in the PR what they say they saw.

## Build slices

1. **Skeleton and menu-bar spike:** Xcode project, menu-bar app with the sandbox off, Demo mode feeding static Potions, and the two tiny Potions rendered to a coloured menu-bar image (checked on light and dark menu bars).
2. **PotionView:** wave, bubbles, spring to a new Level, Low colours, Refill pour, Stale dimming, and the per-minute and on-wake display updates. The animation runs only while the popover is open.
3. **Process plumbing:** `ProcessRunner` with the cleanup rules, `CLILocator` with precedence and validation, the refresh timer, one check per Tool, and the Demo mode pause.
4. **Codex source:** app-server handshake plus parser, with fixture tests.
5. **Claude source:** `get_usage` request plus parser, with fixture tests.
6. **Popover polish:** details text, Tool hiding, empty state and SetupView, CLI path override, launch-at-login toggle.
7. **README:** requirements (both CLIs installed and signed in), what the app runs and stores.

## Open questions

- From 2026-06-15, scripted Claude use (`claude -p`) draws on a separate budget. The usage check reports $0 and makes no model call, but it hasn't been confirmed that it doesn't count against that budget in some other way.

## Deferred

- Keeping `codex app-server` running for live `account/rateLimits/updated` notifications.
- A Reading history, for pace and trends.
- Notarized distribution (needs an Apple Developer account, $99/year).
- Notifications, such as at a Refill or when a Potion turns Low. They need a permission prompt and a setting to turn them off.
- More Tools, where the CLI can't report limits non-interactively (researched 2026-11-30, from third-party sources):
  - Gemini CLI, Copilot CLI and Antigravity show limits only through interactive slash commands (`/stats`, `/usage`, `/credits`). Reading them would mean driving a TUI.
  - Cursor and OpenCode expose no limits through their CLIs. The existing readers use stored credentials, which Potions never touches.
  - Augment (#31) and Kiro (#32) look possible but report credit cycles, not 5h/7d Windows.
