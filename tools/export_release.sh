#!/usr/bin/env bash
# Exports a playtest build and checks the exported game. It uploads nothing and changes no version numbers.
# Run tools/check_all.sh first, with the version already raised (docs/RELEASES.md has the whole checklist).
#   tools/export_release.sh               exports everything, then runs the usual eight parts of the check on it
#   tools/export_release.sh night story   the same, but runs those parts of the check instead
# The builds go in build/windows, build/linux, build/web and build/windows-checks.
# GODOT = the console exe, OUT = where the logs go. It stops with an error if anything's wrong.
here="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/c/Users/Steve/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
OUT="${OUT:-$here/check-logs/export}"
parts="${*:-elsewhere kite scenes firstdock guide save menu credits}"
mkdir -p "$OUT"
bad=0
start=$SECONDS
version="$(grep -oE '^config/version="[^"]+"' "$here/prototypes/playable-ship/project.godot" | cut -d'"' -f2)"
echo "Exporting $version"
for p in "Windows" "Linux" "Windows with checks" "Web"; do
	log="$OUT/export-${p// /-}.log"
	file="$(grep -A8 "^name=\"$p\"$" "$here/prototypes/playable-ship/export_presets.cfg" | grep -oE '^export_path="[^"]+"' | cut -d'"' -f2)"
	file="$here/prototypes/playable-ship/$file"
	mkdir -p "$(dirname "$file")"
	began=$(date +%s)
	"$GODOT" --headless --path "$here/prototypes/playable-ship" --export-release "$p" > "$log" 2>&1
	code=$?
	errors=$(grep -a -c 'SCRIPT ERROR' "$log")
	# An export can fail and still end without an error, so look for a fresh file too.
	fresh=yes; [ -f "$file" ] && [ "$(stat -c %Y "$file")" -ge "$began" ] || fresh=no
	echo "export $p: code $code, $errors script errors, new file: $fresh"
	[ "$code" = 0 ] && [ "$errors" = 0 ] && [ "$fresh" = yes ] || bad=1
done
[ "$bad" = 0 ] || { echo "FAILED: an export went wrong, so nothing was checked. The logs are in $OUT"; exit 1; }
one() {
	mkdir -p "$OUT/data-$1"
	APPDATA="$(cygpath -w "$OUT/data-$1")" timeout 900 ./SkiesOfHesper.exe --headless --fixed-fps 60 --log-file "$(cygpath -w "$OUT/$1.log")" -- "--check=$1" > "$OUT/$1.out" 2>&1
	line="$(cat "$OUT/$1.out" "$OUT/$1.log" | grep -a -E '^[0-9]+ checks, [0-9]+ failed' | tail -1)"
	errors=$(cat "$OUT/$1.out" "$OUT/$1.log" | grep -a -c 'SCRIPT ERROR')
	echo "exported $1: ${line:-did not finish}, $errors script errors"
	[[ "$line" == *", 0 failed"* ]] && [ "$errors" = 0 ]
}
export -f one; export OUT
cd "$here/build/windows-checks" || exit 1
echo $parts | tr ' ' '\n' | xargs -P 8 -I{} bash -c 'one {}' || bad=1
ls -la --time-style=+%F_%H:%M "$here"/build/{windows,linux}/SkiesOfHesper* "$here/build/web/index.pck"
[ "$bad" = 0 ] && echo "ALL GOOD: $version exported and checked in $((SECONDS - start)) seconds" || { echo "FAILED: see $OUT"; exit 1; }
