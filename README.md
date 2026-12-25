# Potions

A macOS menu-bar app that shows how much of your Claude and Codex usage limits is left, as animated potion bottles.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/demo-dark.gif">
  <img src="docs/images/demo-light.gif" alt="The Potions popover in Demo mode: Claude's 5h and 7d Potions in amber drain slowly while Codex's 5h Potion runs out, turns red as it goes Low, then refills in green. Each shows its Level left and the time it refills" width="360">
</picture>

It asks your own `claude` and `codex` CLIs for your limits. That runs no model, and Potions itself makes no network requests and saves no usage data.

Status: early. The app starts with Demo mode off and shows your real Claude and Codex usage. Turn on Demo mode in the gear menu to see made-up Readings instead.

The gear menu also changes how the Potions look: a Style (Low poly or Smooth), an Effect inside the liquid, and a colour for each Tool.

Free and open source under the [MIT License](LICENSE). Potions is an independent project, not affiliated with or endorsed by Anthropic or OpenAI.

## Install

Download `Potions-<version>.zip` from the [latest release](https://github.com/kevveth/potions/releases/latest), unzip it, and move `Potions.app` to Applications. It runs on Apple Silicon and Intel Macs.

The app isn't notarized (that needs a paid Apple Developer account), so macOS blocks it the first time. Open it once, then go to System Settings › Privacy & Security, click **Open Anyway** next to the message about Potions, and confirm. After that it opens normally.

The app doesn't check for updates. Watch the repository's releases on GitHub to hear about new versions.

If you have the [`gh` CLI](https://cli.github.com) signed in, this installs the newest release over your copy, then quits and relaunches the app (it does nothing if you're up to date):

```bash
scripts/install-latest.sh
```

### Build from source

You need Xcode 26 or later: older Swift compilers fail to build the app.

```bash
git clone https://github.com/kevveth/potions.git && cd potions
```

```bash
xcodebuild -project Potions.xcodeproj -scheme Potions -configuration Release -destination 'platform=macOS' -derivedDataPath build build
```

```bash
cp -R build/Build/Products/Release/Potions.app /Applications/ && open /Applications/Potions.app
```

The app has no Dock icon: look for two small Potions in the menu bar, and quit from the gear menu in the popover. Keep it in one place before you turn on Launch at login, since that remembers where the app is.

## Develop

Build and open a debug copy from the repo folder:

```bash
xcodebuild -project Potions.xcodeproj -scheme Potions -destination 'platform=macOS' -derivedDataPath build build
```

```bash
open build/Build/Products/Debug/Potions.app
```

To run every check (the lint rules, then the tests), as CI does on each pull request:

```bash
scripts/check.sh
```

To check the views without the menu bar, draw them to PNGs in light and dark (written to `build/renders`):

```bash
scripts/render-views.sh
```

The README header is a recording of the popover in Demo mode. Redo it whenever the popover's text or layout changes (takes about 15 seconds and needs `ffmpeg`; a small window shows on screen while it records). It writes `docs/images/demo-light.gif` and `demo-dark.gif`:

```bash
scripts/record-demo.sh
```

To see the running app's open windows (the popover while it's open, the floating window), save them as PNGs in `build/captures`. This needs Screen Recording permission for the app running it, and can't capture menus:

```bash
scripts/capture-windows.sh
```

## Requirements

- macOS 14 Sonoma or later.
- The `claude` CLI (Claude Code), signed in with a Claude Pro, Max or Ultra plan, for the Claude Potions.
- The `codex` CLI, signed in with ChatGPT, for the Codex Potions.

You can have just one of the two. The other Tool's Potions are hidden. With neither, the menu bar shows one empty Potion outline, and the popover says "Checking for Readings…" during the first check, then names each Tool's problem (CLI missing, can't open it, signed out, no usage limits, or check failed) with Choose CLI…, Retry (⌘R) and Try Demo mode. You can also choose a CLI from the gear menu.

The gear menu has a Launch at login toggle, off until you turn it on. It reads the system's setting each time the popover opens, so it follows System Settings > General > Login Items.

## How it gets your usage

Every few minutes, Potions asks each CLI for your current limits:

- **Claude:** it runs `claude` and asks it for plan usage, which is the same information `/usage` shows.
- **Codex:** it runs `codex app-server` and calls its `account/rateLimits/read` method.

These checks don't run a model: in testing they used 0 tokens and left the percentages unchanged. Whether Claude counts them against its separate budget for scripted use isn't confirmed. The numbers come from your accounts, so they include usage from other devices. Claude checks skip your Claude Code settings, so your hooks don't run on every check.

## What is stored locally

Potions keeps only the latest Readings, in memory: no usage data is written to disk. It makes no network requests and never reads your logins itself; the CLIs handle that.

It does save your settings (CLI paths, shown Tools, Potion colors, appearance and the floating window's position) in the app's preferences, and creates an empty folder in its caches for Claude checks to run in.

## Contributing

Issues and pull requests are welcome. [docs/spec.md](docs/spec.md) has the design and [GLOSSARY.md](GLOSSARY.md) the terms; please use those terms in code and issues. Run `scripts/check.sh` before opening a pull request; CI runs the same thing.

Tests never run the real CLIs, and test fixtures are made up, never copied from a real account. [AGENTS.md](AGENTS.md) has the project rules for coding agents. If you use Claude Code, `.claude/settings.json` runs a `git fetch` at the start of each session to warn when your branch is behind `main`.
