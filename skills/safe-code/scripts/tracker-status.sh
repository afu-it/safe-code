#!/usr/bin/env bash
# Internal read-only protocol shared by check and the session brief.
set -u
export GIT_NO_LAZY_FETCH=1 LC_ALL=C
finish() { printf '%s\n' "$1"; exit 0; }
cd -- "$1" || finish unknown
file=.safe-code/context/progress-tracker.md
if [ -L .safe-code ] || [ -L .safe-code/context ] || [ -L "$file" ]; then
	finish unsafe
fi
[ -f "$file" ] || finish unstamped
stamp=$(awk '
	/^last_synced_commit:/ {
		sub(/^last_synced_commit:[[:space:]]*/, "")
		sub(/[[:space:]]+$/, "")
		value=$0
		count++
	}
	END { if (count) print (count == 1 ? value : "invalid") }
' "$file") || finish unknown
case "$stamp" in ""|none|-) finish unstamped ;; esac
[[ "$stamp" =~ ^[0-9a-f]{7,40}$|^[0-9a-f]{64}$ ]] || finish invalid
head=$(git rev-parse --verify 'HEAD^{commit}' 2>/dev/null) || finish unknown
saved=$(git rev-parse --verify "$stamp^{commit}" 2>/dev/null) || finish unknown
[[ "$saved" == "$stamp"* ]] || finish unknown
[ "$head" != "$saved" ] || finish aligned
git merge-base --is-ancestor "$saved" "$head" 2>/dev/null || finish non-ancestor
# A subject or body mentioning Safe-Code is not a trailer. Accept legacy x.y.
trailers=$(git log --no-show-signature -201 --format='stamp:%(trailers:key=Safe-Code,valueonly,separator=%x2C)' "$saved..$head" -- 2>/dev/null) || finish unknown
[ -n "$trailers" ] || finish unknown
printf '%s\n' "$trailers" | awk '
	!/^stamp:v?[0-9]+[.][0-9]+([.][0-9]+)?$/ { drift++ }
	END {
		if (NR > 200) print "limit"
		else if (drift) print "review " drift
		else print "save-only"
	}'
