#!/bin/bash
# Re-run a workflow run until GitHub actually gives it a macOS runner (capacity failures only), then print the result.
id=$1
for attempt in 1 2 3 4 5 6; do
  gh run watch "$id" --interval 30 > /dev/null 2>&1
  if gh run view "$id" 2>&1 | grep -q "not acquired"; then echo "attempt $attempt: no runner, re-running"; gh run rerun "$id" > /dev/null 2>&1; sleep 20; else break; fi
done
echo "RESULT $id: $(gh run view "$id" --json conclusion -q .conclusion)"
