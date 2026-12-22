#!/usr/bin/env bash
# Compiles every GDScript file and prints parse errors with their location.
cd "$(dirname "$0")/../game" || exit 2
timeout 60 ${GODOT:-godot} --headless --path . --import 2>&1 | grep -A2 -E 'Parse Error|Compile Error|Failed to load' | grep -vE '^--' | sort -u | head -${1:-40}
