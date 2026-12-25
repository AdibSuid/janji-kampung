#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
log="docs/upgrade/${1:-checks}"
mkdir -p "$log"
for suite in rules systems integration upgrade; do
    result="$log/$suite.log"
    if ! godot --headless --fixed-fps 60 -s "tests/test_$suite.gd" > "$result" 2>&1 || grep -Eq 'SCRIPT ERROR|^FAIL|^ERROR:' "$result" 2>/dev/null || ! grep -q 'passed' "$result"; then
        head -30 "$result"
        exit 1
    fi
    tail -6 "$result"
done
