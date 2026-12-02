#!/bin/zsh
# One build turn through the codex CLI, reporting what it cost.
#
#   agents/codex-build.sh <prompt> <output path> <tokens path> [extra codex flags...]
#
# The builder side of the pair. `-s workspace-write` lets it edit the project and
# nothing outside it. Use agents/codex-review.sh when codex is reviewing: a reviewer
# that can edit the files under review can fix what it finds without saying so.

set -e

if [[ $# -lt 3 ]]; then
  print -u2 "usage: codex-build.sh <prompt> <output path> <tokens path> [codex flags...]"
  exit 2
fi

prompt=$1
output=$2
tokens=$3
shift 3

errors=$(mktemp -t codex-build)
trap 'rm -f -- "$errors"' EXIT

# </dev/null is required. codex exec blocks forever reading stdin when stdin is not a
# terminal, printing "Reading additional input from stdin..." and nothing after it.
# -- keeps a prompt that starts with a dash a prompt rather than a flag.
# The model is named here rather than taken from the user config. A model pinned there
# that the account cannot use fails every turn with a 400 and no round is recorded. It
# sits before the caller's flags, so passing -m overrides it.
codex exec -C . --skip-git-repo-check -o "$output" -m "${CODEX_MODEL:-gpt-5.6-sol}" "$@" -s workspace-write -- "$prompt" \
  </dev/null 2>"$errors"

# codex prints "tokens used" and then the number, with thousands separators, on stderr.
# Nothing is written when the line is absent, so the turn is recorded as null rather
# than as having cost zero.
count=$(grep -A1 '^tokens used' "$errors" | tail -1 | tr -d ' ,')
if [[ "$count" == <-> ]]; then
  print -rn -- "$count" >"$tokens"
fi
