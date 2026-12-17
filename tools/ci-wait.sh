#!/bin/bash
# Wait for a CI run, print the test summary, download screenshots into design-review/<name>/screens.
id=$1; name=$2
gh run watch "$id" --interval 20 > /dev/null 2>&1
gh run view "$id" --log 2>/dev/null | grep -E "error:|Test Case .* failed|Executed [0-9]+ tests|\*\* (TEST|BUILD)" | sed 's/^[^Z]*Z //' | grep -v "36;1m" | sort -u | cut -c1-330 | head -60
rm -rf "design-review/$name"; mkdir -p "design-review/$name"
gh run download "$id" -n screenshots -D "design-review/$name/screens" 2>&1 | tail -1
ls "design-review/$name/screens" | wc -l
