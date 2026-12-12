#!/bin/bash
# Stop hook: before a turn ends, run `make lint` on a tree that changed since the last clean check. A failure is
# handed back to Claude once. `make check` is still the gate before a change is called done.
set -uo pipefail
input=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$input")" = true ] && exit 0

# The session may be working in a worktree while CLAUDE_PROJECT_DIR names the main checkout: check the tree it is in,
# as long as it belongs to this repository.
common() { git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null; }
project=${CLAUDE_PROJECT_DIR:-.}
cwd=$(jq -r '.cwd // empty' <<<"$input")
tree=$project
if [ -n "$cwd" ] && [ -n "$(common "$cwd")" ] && [ "$(common "$cwd")" = "$(common "$project")" ]; then
  tree=$(git -C "$cwd" rev-parse --show-toplevel)
fi
cd "$tree" || exit 0

stamp=$(git rev-parse --git-path claude-stop-check) || exit 0
log=$stamp.log
state=$({ git rev-parse HEAD; git diff HEAD
  git ls-files --others --exclude-standard -z | xargs -0 shasum; } 2>/dev/null | shasum | cut -d' ' -f1)
[ "$(cat "$stamp" 2>/dev/null)" = "$state" ] && exit 0

if ! make lint >"$log" 2>&1; then
  {
    echo "\`make lint\` failed in $tree:"
    grep -E '^[^[:space:]]+:[0-9]+:|error|failed' "$log" | head -30
    echo "The whole log: $log"
  } >&2
  exit 2
fi
echo "$state" >"$stamp"
