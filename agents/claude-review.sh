#!/bin/zsh
# One review turn through the claude CLI, read-only, reporting what it cost.
#
#   agents/claude-review.sh <prompt> <output path> <tokens path> [extra claude flags...]
#
# The reviewer side of the pair. The tool list holds it to reading: no Edit, no Write,
# no Bash. A reviewer that can edit the files under review can fix what it finds
# without saying so, and the argument is the record.
#
# The cost of that is real. A reviewer that cannot run anything cannot verify what it
# claims, so its findings say unverified and the builder confirms them.

set -e

if [[ $# -lt 3 ]]; then
  print -u2 "usage: claude-review.sh <prompt> <output path> <tokens path> [claude flags...]"
  exit 2
fi

prompt=$1
output=$2
tokens=$3
shift 3

raw=$(mktemp -t claude-review)
trap 'rm -f -- "$raw"' EXIT

# --tools before the caller's flags, --permission-mode plan after, so a passed
# permission flag cannot put edits back. -- keeps a dashed prompt a prompt.
claude -p --output-format json --tools "Read,Grep,Glob" "$@" \
  --permission-mode plan -- "$prompt" </dev/null >"$raw"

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
