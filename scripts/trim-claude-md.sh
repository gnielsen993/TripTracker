#!/usr/bin/env bash
#
# trim-claude-md.sh — re-apply the CLAUDE.md trim after a GSD regeneration.
#
# GSD's `generate-claude-md` re-injects the auto-managed sections. This script
# removes the ones we deliberately cut — stack, conventions, architecture,
# skills — wherever they landed (in place or reappended at end of file), and
# leaves project / workflow / profile untouched.
#
# Idempotent: safe to run any time; a no-op if CLAUDE.md is already clean.
# AGENTS.md is a symlink to CLAUDE.md, so this fixes both.
#
# Usage:  ./scripts/trim-claude-md.sh
# See:    docs/CLAUDE-MD-MAINTENANCE.md
set -euo pipefail

# Resolve repo root from this script's location (works from any cwd).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FILE="$ROOT/CLAUDE.md"

if [ ! -f "$FILE" ]; then
  echo "error: $FILE not found" >&2
  exit 1
fi

# Sections to strip (markers included). Keep: project, workflow, profile.
TARGETS="stack conventions architecture skills"

before_lines=$(wc -l < "$FILE" | tr -d ' ')
tmp="$(mktemp)"

awk -v targets="$TARGETS" '
BEGIN {
  n = split(targets, a, " ")
  for (i = 1; i <= n; i++) drop[a[i]] = 1
  skip = 0
  removed = 0
}
{
  if (skip == 0) {
    # Detect a start marker for a target section: <!-- GSD:NAME-start ...
    if (match($0, /^<!-- GSD:[a-z]+-start/)) {
      name = $0
      sub(/^<!-- GSD:/, "", name)
      sub(/-start.*$/, "", name)
      if (name in drop) {
        endm = "<!-- GSD:" name "-end -->"
        skip = 1
        removed = 1
        next
      }
    }
    print
  } else {
    if (index($0, endm) > 0) skip = 0
    next
  }
}
END {
  # Signal on stderr whether anything was removed.
  if (removed) print "removed" > "/dev/stderr"
}
' "$FILE" 2> "$tmp.flag" > "$tmp.body" || true

# Collapse runs of blank lines to a single blank line for tidiness.
cat -s "$tmp.body" > "$tmp"
rm -f "$tmp.body"

after_lines=$(wc -l < "$tmp" | tr -d ' ')

if grep -q "removed" "$tmp.flag" 2>/dev/null; then
  mv "$tmp" "$FILE"
  echo "trimmed CLAUDE.md: ${before_lines} -> ${after_lines} lines"
  echo "review with: git diff CLAUDE.md"
else
  rm -f "$tmp"
  echo "CLAUDE.md already clean — no managed dump/stub sections present (${before_lines} lines)"
fi
rm -f "$tmp.flag"
