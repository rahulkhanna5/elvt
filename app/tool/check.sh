#!/bin/sh
# Runs the analyser and the tests at the same time. Prints failures only.
export PATH="$HOME/development/flutter/bin:$PATH"; cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d); dart analyze lib test > "$out/analyze" 2>&1 &
flutter test --no-pub -j 4 -r failures-only > "$out/tests" 2>&1 &
wait
for f in "$out"/*; do echo "== $(basename "$f"): $(tail -1 "$f")"; grep -q 'No issues found\|All tests passed' "$f" || head -${LINES_MAX:-60} "$f"; done
