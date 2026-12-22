#!/usr/bin/env bash
# Compiles every GDScript file and prints parse errors with their location.
cd "$(dirname "$0")/../game" || exit 2
timeout 40 ${GODOT:-godot} --headless --path . -s res://tests/compile_all.gd 2>&1 | grep -A1 -E 'Parse Error|Compile Error|^BAD|compiled' | grep -vE '^--|Failed to compile dep' | awk '!s[$0]++' | head -${1:-40}
