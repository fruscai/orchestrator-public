#!/bin/zsh
# One coordinator turn through the codex CLI, read-only, reporting what it cost.
#
#   agents/codex-turn.sh <prompt> <output path> <tokens path> [extra codex flags...]
#
# Read-only is not a flag the caller passes: this is the reviewer's command, and a
# reviewer that can edit the files under review can fix what it finds without saying so.

set -e

if [[ $# -lt 3 ]]; then
  print -u2 "usage: codex-turn.sh <prompt> <output path> <tokens path> [codex flags...]"
  exit 2
fi

prompt=$1
output=$2
tokens=$3
shift 3

errors=$(mktemp -t codex-turn)
trap 'rm -f -- "$errors"' EXIT

# </dev/null is required. codex exec blocks forever reading stdin when stdin is not a
# terminal, printing "Reading additional input from stdin..." and nothing after it.
# -s read-only sits after the caller's flags so a passed sandbox flag either loses to
# it or refuses to parse, and -- keeps a prompt that starts with a dash a prompt.
# The model is named here rather than taken from the user config. A model pinned there
# that the account cannot use fails every turn with a 400 and no round is recorded. It
# sits before the caller's flags, so passing -m overrides it.
codex exec -C . --skip-git-repo-check -o "$output" -m "${CODEX_MODEL:-gpt-5.6-sol}" "$@" -s read-only -- "$prompt" \
  </dev/null 2>"$errors"

# codex prints "tokens used" and then the number, with thousands separators, on stderr.
# Nothing is written when the line is absent, so the turn is recorded as null rather
# than as having cost zero.
count=$(grep -A1 '^tokens used' "$errors" | tail -1 | tr -d ' ,')
if [[ "$count" == <-> ]]; then
  print -rn -- "$count" >"$tokens"
fi
