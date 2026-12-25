#!/bin/sh
# tools/sim_battles.lua on 4 processes, then one report. Arguments are passed through, e.g.
#   sh tools/sim_battles.sh --set=campaign --n=60
# LUAJIT=/path/to/luajit overrides the interpreter.
LJ="${LUAJIT:-luajit}"
DIR="${TMPDIR:-/tmp}/sim_battles.$$"
mkdir -p "$DIR" || exit 1
for i in 1 2 3 4; do
	"$LJ" tools/sim_battles.lua "$@" --shard=$i/4 >"$DIR/$i.tsv" &
	PIDS="$PIDS $!"
done
FAIL=0
for p in $PIDS; do wait $p || FAIL=1; done
"$LJ" tools/sim_battles.lua --report "$DIR/1.tsv" "$DIR/2.tsv" "$DIR/3.tsv" "$DIR/4.tsv"
rm -rf "$DIR"
exit $FAIL
