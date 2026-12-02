#!/bin/zsh
# One coordinator turn through the claude CLI, reporting what it cost.
#
#   agents/claude-turn.sh <prompt> <output path> <tokens path> [extra claude flags...]
#
# The coordinator fills the three paths from {prompt}, {output} and {tokens}. The reply
# goes to the output path and the token count to the tokens path, so the coordinator
# parses no tool's output format.

set -e

if [[ $# -lt 3 ]]; then
  print -u2 "usage: claude-turn.sh <prompt> <output path> <tokens path> [claude flags...]"
  exit 2
fi

prompt=$1
output=$2
tokens=$3
shift 3

raw=$(mktemp -t claude-turn)
trap 'rm -f -- "$raw"' EXIT

# -- keeps a prompt that starts with a dash a prompt rather than a flag.
claude -p --output-format json "$@" -- "$prompt" </dev/null >"$raw"

# The reply and the count come out of the same object, so a turn cannot report a cost
# for a reply that was never written.
python3 - "$raw" "$output" "$tokens" <<'PY'
import json, sys

raw, output, tokens = sys.argv[1:4]
with open(raw, encoding="utf-8") as handle:
    result = json.load(handle)

with open(output, "w", encoding="utf-8") as handle:
    handle.write(result.get("result", ""))

usage = result.get("usage") or {}
# Every token the turn moved, not only the ones generated. Cache reads are the number
# that grows with thread length and the one worth watching.
counted = sum(
    usage.get(field) or 0
    for field in ("input_tokens", "cache_creation_input_tokens",
                  "cache_read_input_tokens", "output_tokens")
)
# Nothing written when there is nothing to report, so the turn is recorded as null
# rather than as having cost zero.
if counted:
    with open(tokens, "w", encoding="utf-8") as handle:
        handle.write(str(counted))
PY
