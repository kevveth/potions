# Potions

A macOS menu-bar app that shows how much of your Claude and Codex usage limits is left, as animated potion bottles. See [docs/spec.md](docs/spec.md) for the design and [GLOSSARY.md](GLOSSARY.md) for the terms.

Status: designed, not built yet.

## Requirements

- macOS 14 Sonoma or later.
- The `claude` CLI (Claude Code), signed in with a Claude Pro, Max or Ultra plan, for the Claude potions.
- The `codex` CLI, signed in with ChatGPT, for the Codex potions.

You can have just one of the two. The other Tool's potions are hidden.

## How it gets your usage

Every few minutes, Potions asks each CLI for your current limits:

- **Claude:** it runs `claude` and asks it for plan usage, which is the same information `/usage` shows.
- **Codex:** it runs `codex app-server` and calls its `account/rateLimits/read` method.

These checks don't run a model or use any tokens. The numbers come from your accounts, so they include usage from other devices. Each Claude check starts Claude Code for a moment, so any startup hooks you've configured run each time.

## What is stored locally

Nothing is written to disk: Potions keeps only the latest Readings in memory. It makes no network requests and never reads your logins itself; the CLIs handle that.
