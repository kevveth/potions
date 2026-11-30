# Potions: portfolio case study

Source for the Potions entry in `ts-portfolio`, written November 30, 2026. Facts are from this repo's history. The owner's words are kept as given.

## Tagline

A macOS menu-bar app that shows how much of my Claude and Codex usage limits is left, as potion bottles.

## Role, year, status, stack

- Role: idea, design decisions, and review. Coding agents wrote most of the code.
- Year: 2026
- Status: live. A signed download is on [GitHub Releases](https://github.com/kevveth/potions/releases).
- Stack: Swift, SwiftUI, AppKit, Swift Testing, GitHub Actions, Claude Code, Codex.

## Summary

I was using Codex alongside Claude and wanted an easier way to see both their usages, and how different runs were affecting them. Potions puts two tiny bottles in the menu bar. Click them and you get a 5-hour and a 7-day bottle for each tool, with how much is left and when it refills.

Why potions? It's fun, it reminds me of a video game, and I'm trying to conserve my potions.

It went from idea to a released app in four days: 104 commits, 24 merged pull requests, and 109 tests.

## The constraint that shaped it

Potions gets usage only by running the user's own `claude` and `codex` command-line tools. It never reads tokens or credentials, makes no network requests of its own, and stores nothing on disk.

That one rule decided later choices. When I wanted updates to install automatically, the usual Mac updater was out, because it needs the app to go online. A small install script outside the app does the job instead.

## How it was built

My agents did most of the heavy lifting. My part was deciding what to build and keeping it small.

I used [Matt Pocock's agent skills](https://github.com/mattpocock/skills) as the workflow, and I'm surprised by how well it's worked:

1. An agent interviews me about an idea, one round of questions at a time, until every decision is settled.
2. Each piece becomes a GitHub issue with acceptance criteria.
3. An agent builds each issue test-first.
4. Two separate reviewer agents check the change: one against the coding standards, one against the issue.
5. The pull request merges by itself once CI passes.

For example, one round of questions turned "let others install it, keep the popover open, edit the colours, support more tools" into four issues. All four shipped the same day.

## What went wrong, and what changed

- **Tests that shared settings.** Tests running in parallel shared one settings store and failed at random. Now a check fails any test that doesn't use its own.
- **A refactor nobody needed.** An agent recommended restructuring code that already had the shape it wanted. Agents now read the code before recommending changes to it.
- **Missing doc comments.** Reviewers kept catching them after the work was done. A lint rule now catches them first.
- **A feature I couldn't see.** I couldn't see the new features because I was running an old build. Releases now install themselves on my Mac.

## What it doesn't do (yet)

- It isn't notarized, so macOS asks you to allow it once.
- It supports Claude and Codex only. Other tools' command-line tools don't report their limits in a way Potions can read.
