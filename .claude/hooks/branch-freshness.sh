#!/bin/sh
# SessionStart hook: warns when this checkout is behind origin/main, for example
# a reused worktree whose branch was already merged. Prints nothing when current.
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
GIT_TERMINAL_PROMPT=0 git fetch -q origin main 2>/dev/null || exit 0
behind=$(git rev-list --count HEAD..origin/main 2>/dev/null) || exit 0
[ "$behind" -gt 0 ] || exit 0
branch=$(git rev-parse --abbrev-ref HEAD)
ahead=$(git rev-list --count origin/main..HEAD)
if [ "$ahead" -eq 0 ] && [ "$branch" != main ]; then
    echo "Branch $branch is already merged and $behind commits behind origin/main. Before reading code, start a new branch: git switch -c <name> origin/main"
else
    echo "Branch $branch is $behind commits behind origin/main. Before reading code, update it from origin/main."
fi
