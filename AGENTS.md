# Potions agent instructions

Potions is a macOS 14+ SwiftUI menu-bar app showing how much of the user's Claude and Codex usage limits remain, as animated potion bottles. Design: [docs/spec.md](docs/spec.md). Terms: [GLOSSARY.md](GLOSSARY.md). Build, test and render the views: [CONTRIBUTING.md](CONTRIBUTING.md).

## Project rules

- Get usage only by running the user's own `claude` and `codex` CLIs, as docs/spec.md describes. Never read tokens, the Keychain, or credential files, and never call usage endpoints directly.
- Never run the real `claude` or `codex` in tests. Inject a fake ProcessRunner, and use synthetic fixture JSON, never copied from real responses.
- Keep Readings in memory only. Write no usage data to disk, and make no network requests.
- Use the glossary's terms (Tool, Window, Potion, Level, Reading, Refill, Low, Stale, Demo mode) in code, tests, issues and commits. Text people see uses plain words instead: "limits", "Claude", "Codex".

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `kevveth/potions`, managed with the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default triage roles use their own names as labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one root `GLOSSARY.md` and `docs/adr/`, created lazily. See `docs/agents/domain.md`.
