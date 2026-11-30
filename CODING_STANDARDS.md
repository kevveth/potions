# Coding standards

The judgement calls `/code-review` enforces. Mechanical rules live in `scripts/check.sh`, project rules in `AGENTS.md`.

## Doc comments carry rules

Every type, enum case, and non-private member gets a short doc comment (one or two plain sentences) saying what it is and why. `scripts/check.sh` runs SwiftLint's `missing_docs` for most of this, but it skips types that conform to a protocol, so check those by eye. When a comment records a behaviour rule, the rule moves with the code: replacing or renaming the thing must carry the rule to its new home.

Why: replacing `CheckResult.toolUnavailable`/`.failed` with `CheckProblem` deleted the only record that a failed check keeps the previous Reading while every other problem hides the Tool.

## Test state across a second check

When what the popover shows depends on check results, test it across a later check too, including one held mid-run with `FakeProcessRunner.holdNextLaunch()`, not only the first.

Why: "Checking for Readings…" came back on every background check, and only a test of a second check held mid-run (`LiveCodexTests.aLaterCheckKeepsTheLastProblemUntilItAnswers`) catches that.
