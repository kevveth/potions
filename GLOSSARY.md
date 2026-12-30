# Potions

A glanceable display of how much of each AI coding tool's usage limits remains, drawn as potion bottles.

## Language

These terms are for code, tests, issues and design docs. Text people see (the app and the README) says "limits" and names Claude or Codex instead of using Reading, Tool, Window or Level.

**Tool**:
An AI coding assistant whose usage is shown: Claude (Claude Code) or Codex.
_Avoid_: Provider, model, agent

**Window**:
A rolling usage limit a Tool enforces, either 5-hour or 7-day, that resets at a known time.
_Avoid_: Quota, rate limit, period

**Potion**:
The bottle representing one Window of one Tool, such as "Claude 5h".
_Avoid_: Bottle, gauge, meter

**Level**:
The share of a Window that is still unused, from full (nothing used) to empty (limit reached).
_Avoid_: Usage, used percent, fill

**Low**:
Describes a Potion whose Level has dropped below 20%.
_Avoid_: Critical, warning, empty

**Reading**:
One observation of a Tool's Window Levels and reset times, taken at a known moment.
_Avoid_: Sample, snapshot, update

**Refill**:
The moment a Window resets and its Potion returns to full.
_Avoid_: Reset, renewal

**Demo mode**:
A mode in which the Potions are driven by made-up Readings instead of a Tool's real usage.
_Avoid_: Fake mode, test mode, sample data

**Stale**:
Describes a Reading old enough that it may no longer match the Tool's real usage.
_Avoid_: Expired, outdated
