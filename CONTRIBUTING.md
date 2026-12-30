# Working on Potions

Issues and pull requests are welcome. [docs/spec.md](docs/spec.md) has the design and [GLOSSARY.md](GLOSSARY.md) the terms; please use those terms in code and issues, and plain words in anything people see in the app. Run `scripts/check.sh` before opening a pull request; CI runs the same thing.

Tests never run the real CLIs, and test fixtures are made up, never copied from a real account. [AGENTS.md](AGENTS.md) has the project rules for coding agents. If you use Claude Code, `.claude/settings.json` runs a `git fetch` at the start of each session to warn when your branch is behind `main`.

## Build from source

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

Keep the app in one place before you turn on Launch at login, since that remembers where the app is.

## Install the newest release

If you have the [`gh` CLI](https://cli.github.com) signed in, this installs the newest release over your copy, then quits and relaunches the app (it does nothing if you're up to date):

```bash
scripts/install-latest.sh
```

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

To see the running app's open windows (the popover while it's open, the floating window), save them as PNGs in `build/captures`. This needs Screen Recording permission for the app running it, and can't capture menus:

```bash
scripts/capture-windows.sh
```

## Redo the README's pictures

The clip at the top is the floating window's Potions being thrown, tapped, emptied and refilled. The hand is scripted, but the Potions are moved and drawn by the app's own code. Redo it when the bottles or their movement change. It needs `ffmpeg`, and writes `docs/images/throw-light.gif` and `throw-dark.gif`, plus MP4s for posting in `build`:

```bash
scripts/record-throw.sh
```

The picture of the popover is one of the drawn views. Redo it when the popover's text or layout changes:

```bash
scripts/render-views.sh && for look in light dark; do cp build/renders/popover-demo-lowPoly-$look.png docs/images/popover-$look.png; done
```

## How it gets your usage

Every 5 minutes, and when the popover or the floating window opens, Potions asks each CLI for the current limits:

- **Claude:** it runs `claude` and asks it for plan usage, which is the same information `/usage` shows. It skips your Claude Code settings, so your hooks don't run on every check.
- **Codex:** it runs `codex app-server` and calls its `account/rateLimits/read` method.

These checks don't run a model: in testing they used 0 tokens and left the percentages unchanged. The numbers come from your accounts, so they include usage from other devices. The details are in [docs/spec.md](docs/spec.md#data-sources).

## What is stored locally

Potions keeps only the latest Readings, in memory. It saves your settings (CLI paths, shown Tools, Style, Effect, Potion colours, appearance and the floating window's position) in the app's preferences, and creates an empty folder in its caches for Claude checks to run in.
