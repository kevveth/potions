# Potions

A macOS menu-bar app that shows how much of your Claude and Codex usage limits is left, as animated potion bottles. See [docs/spec.md](docs/spec.md) for the design and [GLOSSARY.md](GLOSSARY.md) for the terms.

Status: designed, not built yet. Only the Claude status line script exists so far.

## Claude status line setup

Claude Code only shares your 5-hour and 7-day limit percentages with a status line script. This repo's script saves each Reading for the app and prints the Levels left under your prompt, for example `🧪 5h 62% · 7d 80% left`.

1. Install `jq` if you don't have it: `brew install jq`.
2. Back up `~/.claude/settings.json`, then set its `statusLine` key, keeping every other key:

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "bash ~/Documents/projects/potions/scripts/claude-statusline.sh"
     }
   }
   ```

   Claude Code runs only one status line command. If you already have one that you still want in the terminal, call this script from yours instead, passing it the same input and discarding its output.

3. Send any message in Claude Code. The Reading is saved after the next reply.

The Claude desktop app runs the status line in the background without showing it, so this works there too. Percentages are only sent on Claude Pro, Max and Ultra plans.

## What is stored locally

- `~/.claude/potions/claude-reading.json` holds only your latest Claude Reading: two percentages, their reset times, and when it was taken. It's plain text, readable only by your user account, and overwritten on each update.
- The app reads Codex's own session logs in `~/.codex/sessions` and never writes there.
- Nothing is sent over the network.
