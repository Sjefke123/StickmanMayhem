#!/usr/bin/env bash
# Runs the headless simulation tests, one process per section, in parallel. Stops a section at its first script error.
cd "$(dirname "$0")/../game" || exit 2
OUT=$(mktemp -d); G=${GODOT:-godot}; LIM=${LIM:-150}
run(){ timeout "$LIM" "$G" --headless --path . --fixed-fps 60 -s res://tests/sim_test.gd -- "$@" 2>&1 | awk '/SCRIPT ERROR|Parse Error/{e=1} {print} e{n++} n>8{exit 1}' >"$OUT/$1_${2//,/-}.txt"; }
if [ $# -gt 0 ]; then run "$@"; else
run basics & run weapons & run survival & run bosses & wait
run moves & run modes & wait
run rules & run challenges & wait
run progress & run stress & wait
run arenas volcano,jungle,pirate & run arenas frozen,space,castle & run arenas islands,lab,haunted & run arenas desert,training,classic,sketch & wait
run arenas neon,industrial & run arenas underground,temple,colosseum & wait
fi
grep -hvE '^Godot|^$|leaked|RID|at: |ObjectDB|resources still' "$OUT"/*.txt
! grep -lqE 'SCRIPT ERROR|^FAIL' "$OUT"/*.txt && [ "$(grep -hc ' 0 failed' "$OUT"/*.txt | paste -sd+ | bc)" -ge 1 ]
