#!/usr/bin/env bash
# Internal read-only protocol shared by check and the session brief.
set -u
export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 LC_ALL=C
finish() { printf '%s\n' "$1"; exit 0; }
cd -- "$1" || finish unknown
file=.safe-code/context/progress-tracker.md
if [ -L .safe-code ] || [ -L .safe-code/context ] || [ -L "$file" ]; then
	[ "${2:-}" != --workspace ] || exit 0
	finish unsafe
fi
# Separate from history so an unstamped checkout can still report local work.
if [ "${2:-}" = --workspace ]; then
    set -o pipefail
    if [ -f "$file" ]; then
        branch=$(awk '/^last_synced_branch:/ { n++; print $2; if (NF != 2) exit 1 }
            END { if (n > 1) exit 1 }' "$file") || branch=invalid:
        if [ -n "$branch" ] && [ "$branch" != - ]; then
            if ! git check-ref-format "refs/heads/$branch" 2>/dev/null; then
                echo "Branch marker invalid. Review context."
            elif ! current=$(git symbolic-ref --short -q HEAD 2>/dev/null); then
                echo "Branch detached or unknown. Review context."
            elif [ "$branch" != "$current" ]; then
                echo "Branch differs from saved context."
            fi
        fi
    fi
    # NUL delimiters keep arbitrary filenames out of the brief. Disable rename
    # detection so every record has one path. Count both sides of partial edits.
    counts=$(git -c core.fsmonitor=false status --porcelain=v1 -z --no-renames -uall -- . ':(exclude).safe-code' 2>/dev/null |
        {
            staged=0; modified=0; new=0
            while IFS= read -r -d '' row; do
                if [[ ${row:0:2} == '??' ]]; then
                    new=$((new+1))
                else
                    if [[ ${row:0:1} != ' ' ]]; then staged=$((staged+1)); fi
                    if [[ ${row:1:1} != ' ' ]]; then modified=$((modified+1)); fi
                fi
            done
            echo "$staged staged, $modified unstaged, $new untracked"
        }) || finish "Working tree unknown."
    [ "$counts" = "0 staged, 0 unstaged, 0 untracked" ] || echo "Working tree: $counts"
    exit 0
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
status=$(printf '%s\n' "$trailers" | awk '
	!/^stamp:v?[0-9]+[.][0-9]+([.][0-9]+)?$/ { drift++ }
	END {
		if (NR > 200) print "limit"
		else if (drift) print "review " drift
		else print "save-only"
    }') || finish unknown
[ "$status" = save-only ] || finish "$status"
changed=$(git rev-list --full-history -1 "$saved..$head" -- . ':(exclude).safe-code' 2>/dev/null) || finish unknown
[ -z "$changed" ] || finish project-change
finish save-only
