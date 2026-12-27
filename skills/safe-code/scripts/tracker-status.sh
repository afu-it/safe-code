#!/usr/bin/env bash
# Internal read-only helper shared by check.sh, save-reminder.sh and save.sh.
#   tracker-status.sh <root>               state of the save stamp: unstamped, invalid,
#                                          unsafe, unknown, aligned, or "behind <commits>"
#   tracker-status.sh <root> --stale       one line per note that names a path which
#                                          existed at the last save and is gone now
#   tracker-status.sh <root> --workspace   branch and uncommitted-file counts
set -u
export GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1 LC_ALL=C
mode=${2:-}
finish() { [ "$mode" = --stale ] || printf '%s\n' "$1"; exit 0; }
cd -- "$1" || finish unknown
file=.safe-code/context/progress-tracker.md
if [ -L .safe-code ] || [ -L .safe-code/context ] || [ -L "$file" ]; then
	[ "$mode" != --workspace ] || exit 0
	finish unsafe
fi
# Separate from history so an unstamped checkout can still report local work.
if [ "$mode" = --workspace ]; then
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
# The merge base, not the stamp: a squash merge or another branch leaves the stamp
# outside HEAD's history.
base=$(git merge-base "$saved" "$head" 2>/dev/null) || finish unknown
if [ "$mode" != --stale ]; then
	behind=$(git rev-list --count "$base..$head" -- . ':(exclude).safe-code' 2>/dev/null) || finish unknown
	[ "$behind" != 0 ] || finish aligned
	finish "behind $behind"
fi

# Notes that describe the project as it is now. progress-tracker.md and the specs record
# history, so naming a removed file there is right.
notes=()
for note in AGENTS.md .safe-code/context/{project-overview,architecture,code-standards,ai-workflow-rules,ui-context}.md \
	.safe-code/context/modules/*.md; do
	if [ -f "$note" ] && [ ! -L "$note" ]; then notes+=("$note"); fi
done
[ ${#notes[@]} -gt 0 ] || exit 0
# <note>:<line> TAB <path>, for every word shaped like a project path
cites=$(awk '
	{
		text = $0
		gsub(/[^A-Za-z0-9_.\/@+-]/, " ", text)
		n = split(text, word, " ")
		for (i = 1; i <= n; i++) {
			p = word[i]
			sub(/^\.\//, "", p)
			sub(/[.\/]+$/, "", p)
			if (p ~ /[.\/]/ && p !~ /^[\/-]/ && p !~ /(^|\/)\.\.(\/|$)/) print FILENAME ":" FNR "\t" p
		}
	}' "${notes[@]}")
missing=()
while IFS= read -r path; do
	[ -z "$path" ] || [ -e "$path" ] || missing+=("$path")
done < <(printf '%s\n' "$cites" | cut -f 2 | sort -u)
[ ${#missing[@]} -gt 0 ] || exit 0
was=$(git ls-tree --name-only "$base" -- "${missing[@]}" 2>/dev/null)
[ -n "$was" ] || exit 0
# still in HEAD: deleted in the working tree only, so not settled yet
now=$(git ls-tree --name-only HEAD -- "${missing[@]}" 2>/dev/null)
gone=$(printf '%s\n' "$was" | grep -Fxv -- "${now:-/}")
printf '%s\n' "$cites" | GONE="$gone" awk -F '\t' '
	BEGIN { n = split(ENVIRON["GONE"], path, "\n"); for (i = 1; i <= n; i++) is_gone[path[i]] = 1 }
	is_gone[$2] && !seen[$0]++' | while IFS=$'\t' read -r where path; do
	note=${where%:*}
	# A line written after the last save was written knowing the path was gone.
	if git cat-file -e "$base:./$note" 2>/dev/null; then
		line=$(sed -n "${where##*:}p" "$note")
		git show "$base:./$note" | grep -Fxq -- "$line" || continue
	fi
	printf '%s names %s, which is gone since the last save\n' "$where" "$path"
done
