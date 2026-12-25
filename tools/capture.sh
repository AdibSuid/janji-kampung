#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dir="$PWD/docs/upgrade/$1"
test "$1" != before
mkdir -p "$dir"
godot --path . --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tests/visual_tour.gd -- "$dir" > "$dir/tour.log" 2>&1
tail -6 "$dir/tour.log"
grep -qF '[tour] DONE' "$dir/tour.log"
! grep -E 'SCRIPT ERROR|^ERROR:' "$dir/tour.log"
