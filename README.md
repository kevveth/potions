# Potions

Your Claude and Codex limits, as potions on your Mac.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/throw-dark.gif">
  <img src="docs/images/throw-light.gif" alt="Four glass potion bottles, two amber for Claude and two green for Codex, thrown across a desktop. They swing and slosh as they bounce off the edge. One is tapped, then Claude's drains to empty and its stopper pops off, until it refills." width="560">
</picture>

They drain as you use Claude Code and Codex, turn red when you're running low, and refill when your limit resets. Keep them in the menu bar, or let them float on your screen, where you can throw them around.

**[Download for Mac](https://github.com/kevveth/potions/releases/latest)** · free and open source · macOS 14 or later

> [!NOTE]
> The first time you open Potions, macOS will block it, because the app isn't notarized (Apple charges $99 a year for that). Go to System Settings › Privacy & Security, click **Open Anyway** next to the message about Potions, and confirm. You only do this once. If you'd rather not, you can [build it yourself](CONTRIBUTING.md#build-from-source).

## What you need

Claude Code, Codex, or both, installed as command-line tools and signed in:

- **`claude`**, with a Claude Pro, Max or Ultra plan.
- **`codex`**, signed in with ChatGPT.

Potions finds them by itself. If it can't, it tells you what's wrong and lets you choose where they are.

## Using it

Unzip the download, move Potions to your Applications folder and open it. There's no Dock icon: look for the small bottles in the menu bar.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/popover-dark.png">
  <img src="docs/images/popover-light.png" alt="The Potions menu: a round bottle for each 5-hour limit and a taller one for each weekly limit, with the percentage left and the time it refills under them" width="360">
</picture>

- **In the menu bar**, there's one bottle for Claude and one for Codex. Each shows whichever limit is closest to running out.
- **Click them** to see every limit: the round bottle is your 5-hour limit and the taller one is your weekly limit. Tap or drag a bottle to slosh it.
- **Keep on screen**, in the gear menu, floats the bottles above your other windows. Drag them to move them, let go mid-swing to throw them, and point at one to see how much is left. Right-click to put them away.
- **Make them yours** in the gear menu: low poly or smooth glass, what swirls inside, and the colours.
- **Demo mode**, also in the gear menu, shows made-up numbers so you can watch them drain and refill.

Potions doesn't check for updates. To hear about new versions, watch this repository's releases.

## Is it safe?

Potions never sees your login. Every few minutes it asks the `claude` and `codex` tools you already have how much is left, the same numbers their own usage screens show. In testing, asking used no tokens and left the limits unchanged.

It makes no network requests of its own and never writes your usage to disk. It saves only your settings.

## More

[CONTRIBUTING.md](CONTRIBUTING.md) covers building and working on the app, and [docs/spec.md](docs/spec.md) how it's designed. Bug reports and pull requests are welcome.

[MIT License](LICENSE). Potions is an independent project, not affiliated with or endorsed by Anthropic or OpenAI.
