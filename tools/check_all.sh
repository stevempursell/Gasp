#!/usr/bin/env bash
# Runs every part of the playable ship's check at the same time, each in its own copy of the game.
# Each copy gets its own save and settings folder, so they can't trip over each other.
#   tools/check_all.sh            all parts
#   tools/check_all.sh menu jobs  only those parts
# GODOT = the console exe, JOBS = how many copies at once (default 10), OUT = where the logs go.
here="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/c/Users/Steve/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
JOBS="${JOBS:-10}"
OUT="${OUT:-$here/check-logs}"
# The everyday whole check, run before each commit. It takes about a minute.
ALL="built builder mate talk pad:talk missions story trips shipstats wreckshapes belowdeck firstroom holdspace safetyline plansback horizon fittings embertank foultank filter caches faraway opening growtrip menu credits marks gasp grow oxygen berth lightning share stormjobs mend firstdive helmet lamp
ladder prompt panel valve controls inventory repair zoom
pad:ladder pad:prompt pad:panel pad:valve pad:controls pad:inventory pad:repair pad:zoom
broken boiler_pipe level calm line crowded spots hold upgrades voyage save build
bubble sonar music chart wall side jobs board opensky rooms wrecks gasgrid trade economy citytanks islands naming liftplan under skies cities passers errands highstair gloom cinder cinderdeep elsewhere kite overfull pad:overfull scenes guide pad:guide firstdock landingpad night nightrace homecore wayout homecoming goingdown"
# PARKED 2026-12-09: "salvage" and "noscope" were written round the winch and hook, which are gone. salvage fails and
# noscope never finishes. They need rewriting for line docking and carrying by hand before they go back in the list.
# The long ones: sinking to the bottom with nothing and getting back, with and without mending (4 to 7 minutes each).
# Run them with "tools/check_all.sh slow" before a playtest build. The four old trip checks (trip1 to trip4) are
# retired from both lists: they end a trip with the proof of concept's card, which is out of the game.
SLOW="worst worst_fix"
[ "$*" = "slow" ] && set -- $SLOW
parts="${*:-$ALL}"
rm -rf "$OUT"; mkdir -p "$OUT"
export GODOT OUT here
one() {
	name="${1//:/-}"
	mkdir -p "$OUT/data-$name"
	start=$SECONDS
	APPDATA="$(cygpath -w "$OUT/data-$name")" timeout 3000 "$GODOT" --headless --fixed-fps 60 --path "$here/prototypes/playable-ship" -- "--check=$1" > "$OUT/$name.log" 2>&1
	echo "$? $((SECONDS - start))s" > "$OUT/$name.exit"
}
export -f one
start=$SECONDS
echo $parts | tr ' ' '\n' | xargs -P "$JOBS" -I{} bash -c 'one {}'
total=0; failed=0; bad=""
for p in $parts; do
	name="${p//:/-}"
	line="$(grep -a -E '^[0-9]+ checks, [0-9]+ failed' "$OUT/$name.log" | tail -1)"
	if [ -z "$line" ]; then bad="$bad $p(did-not-finish)"; continue; fi
	c="${line%% *}"; f="$(echo "$line" | sed -E 's/.*, ([0-9]+) failed/\1/')"
	total=$((total + c)); failed=$((failed + f))
	[ "$f" != 0 ] && bad="$bad $p"
	# A script error stops a check partway, and what it never got to isn't counted as failed.
	grep -a -q 'SCRIPT ERROR' "$OUT/$name.log" && bad="$bad $p(script-error)"
	printf '%-16s %4s checks %3s failed  %s\n' "$p" "$c" "$f" "$(cut -d' ' -f2 "$OUT/$name.exit")"
done
grep -a -H -E '^FAIL|SCRIPT ERROR|^ERROR' "$OUT"/*.log | grep -v 'still in use at exit' | sed "s|$OUT/||"
echo "$total checks, $failed failed, in $((SECONDS - start)) seconds"
if [ -n "$bad" ]; then echo "FAILED:$bad"; exit 1; fi
echo "ALL GOOD"
