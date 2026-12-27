#!/usr/bin/env bash
#
# safe-code save: the mechanical half of `/safe-code --save`. The agent writes the notes;
# this script checks them, commits, stamps, and commits the notes last.
#
# Usage (every path is relative to the project root):
#   bash save.sh [--commit "<type: subject>" <file>...]... [--notes <file>...] [--no-commit]
#
#   --commit     one local commit of exactly these files, outside .safe-code/. Repeat it in
#                the order the commits should land. Name a deleted file like any other.
#   --notes      the .safe-code/ files written for this save (context, module notes, specs,
#                CHANGELOG.md). The six session files and progress-tracker.md are always in.
#   --no-commit  check and stamp the notes on disk, commit nothing
#
# When .gitignore lacks the lines for .safe-code/.last-save and .safe-code/backups/, they are
# added: in the --commit that names .gitignore, else in a commit of their own. If the file
# also holds uncommitted edits of yours, it has to be named.
#
# Order: check -> code commits -> stamp the notes -> commit the notes.
#   exit 2  refused before the first change; the reasons are listed
#   exit 1  stopped partway; fix the cause and run the same command again
# A rerun skips what is already done. Only the files named above are staged, whole.
# Nothing is ever pushed, and a commit hook is never bypassed.
set -u
USER_LC_ALL="${LC_ALL-}" # commit hooks run in the user's own locale
export LC_ALL=C

HERE="$(cd "$(dirname "$0")" && pwd -P)"
BRAIN=.safe-code
OWN=("$BRAIN/ACTIVE.md" "$BRAIN/SESSION.md" "$BRAIN/LOG.md" "$BRAIN/BACKLOG.md" "$BRAIN/MEMORY.md" "$BRAIN/safe-refactor-code.md")
TRACKER="$BRAIN/context/progress-tracker.md"
SAVED="$BRAIN/.last-save"
COPIES="$BRAIN/backups"

PROBLEMS=()
problem() { PROBLEMS+=("$1"); }
refuse_if_any() {
	[ ${#PROBLEMS[@]} -gt 0 ] || return 0
	{
		echo "save.sh: refused, nothing was changed"
		printf '  - %s\n' "${PROBLEMS[@]}"
	} >&2
	exit 2
}
stop() {
	{
		echo "save.sh: stopped before the save was finished"
		printf '  %s\n' "$@"
		echo "  Then run the same command again: finished steps are skipped."
	} >&2
	exit 1
}

# ---- arguments ---------------------------------------------------------------------
MSGS=()
FILES=() # every --commit file
OF=()    # OF[i]: the index in MSGS that FILES[i] belongs to
NOTES=()
COMMIT=1
into=""
while [ $# -gt 0 ]; do
	case "$1" in
	--commit)
		into=commit
		MSGS+=("${2:-}")
		[ $# -gt 1 ] && shift
		;;
	--notes) into=notes ;;
	--no-commit) COMMIT=0 ;;
	-h | --help)
		sed -n '1d; /^[^#]/q; s/^# \{0,1\}//p' "$0"
		exit 0
		;;
	-*) problem "unknown option $1" ;;
	*)
		p="${1#./}"
		case "$into" in
		commit)
			FILES+=("$p")
			OF+=($((${#MSGS[@]} - 1)))
			;;
		notes) NOTES+=("$p") ;;
		*) problem "$1 comes before --commit or --notes" ;;
		esac
		;;
	esac
	shift
done

# ---- project root: the nearest .safe-code/, never above the git toplevel ---------------
TOP="$(git rev-parse --show-toplevel 2>/dev/null)"
IS_GIT=0
[ -n "$TOP" ] && IS_GIT=1
ROOT="$(pwd -P)"
while [ ! -d "$ROOT/$BRAIN" ] && [ "$ROOT" != "$TOP" ] && [ "$ROOT" != / ]; do ROOT="$(dirname "$ROOT")"; done
cd "$ROOT" || exit 2
[ -d "$BRAIN" ] || problem "no .safe-code/ here: run /safe-code first"
refuse_if_any
VERSION="$(sed -nE 's/^version:[[:space:]]*"?([0-9.]+)"?.*/\1/p' "$HERE/../SKILL.md" 2>/dev/null | head -n 1)"
[ -n "$VERSION" ] || problem "no version in $HERE/../SKILL.md: reinstall the skill"

# ---- git helpers. :(literal) keeps [id].ts and friends from being read as patterns ------
changed() { [ "$IS_GIT" -eq 1 ] && [ -n "$(git status --porcelain --untracked-files=all -- ":(literal)$1" 2>/dev/null)" ]; }
exists() { [ -e "$1" ] || [ -L "$1" ]; }
known() { exists "$1" || [ -n "$(git log -1 --format=%h -- ":(literal)$1" 2>/dev/null)" ]; }
ignored() { [ "$IS_GIT" -eq 1 ] && git check-ignore -q "$@" 2>/dev/null; }

LOCAL_ONLY=0
if ignored --no-index "$BRAIN/" || ignored --no-index "$BRAIN/context/"; then LOCAL_ONLY=1; fi
# a note git may hold: an ignored one stays on disk, even while git still tracks it
shared() { [ "$IS_GIT" -eq 1 ] && [ "$LOCAL_ONLY" -eq 0 ] && ! ignored --no-index "$1"; }

# ---- check the files named on the command line -----------------------------------------
if [ ${#MSGS[@]} -gt 0 ]; then
	[ "$IS_GIT" -eq 1 ] || problem "--commit: no git repository here"
	[ "$COMMIT" -eq 1 ] || problem "--commit and --no-commit do not go together"
	i=0
	while [ $i -lt ${#MSGS[@]} ]; do
		case "${MSGS[$i]}" in "" | -*) problem "--commit needs a message first" ;; esac
		case " ${OF[*]-} " in *" $i "*) ;; *) problem "commit '${MSGS[$i]%%$'\n'*}' names no file" ;; esac
		i=$((i + 1))
	done
fi
inside() {
	case "/$1/" in */../* | //*)
		problem "$1 is outside the project, or not relative to the project root"
		return 1
		;;
	esac
	if { [ -d "$1" ] && [ ! -L "$1" ]; } || { ! exists "$1" && [ -n "$(git ls-tree -d HEAD -- "$1" 2>/dev/null)" ]; }; then
		problem "$1 is a folder: name its files, so nothing else is staged"
		return 1
	fi
	if ! known "$1"; then
		problem "$1 does not exist and git never had it"
		return 1
	fi
}
for p in ${FILES[@]+"${FILES[@]}"}; do
	inside "$p" || continue
	case "$p" in "$BRAIN"/*)
		problem "$p goes under --notes: notes are committed last"
		continue
		;;
	esac
	if ignored -- "$p"; then problem "$p is ignored by git"; fi
done
while IFS= read -r p; do
	[ -z "$p" ] || problem "$p is in two commits: put it in one"
done < <(printf '%s\n' ${FILES[@]+"${FILES[@]}"} | sort | uniq -d)
kept=()
for p in ${NOTES[@]+"${NOTES[@]}"}; do
	case "$p" in
	"$BRAIN"/context/current-issues.md | "$BRAIN"/context/user-preferences.local.md | "$BRAIN"/security/* | "$COPIES"/* | "$SAVED")
		echo "skip: $p always stays local"
		continue
		;;
	"$BRAIN"/*) ;;
	*)
		problem "$p is not a note: commit it with --commit"
		continue
		;;
	esac
	if inside "$p"; then kept+=("$p"); fi
done
NOTES=(${kept[@]+"${kept[@]}"})
listed() {
	local f
	for f in ${FILES[@]+"${FILES[@]}"} ${NOTES[@]+"${NOTES[@]}"}; do [ "$f" != "$1" ] || return 0; done
	return 1
}

if [ -L "$BRAIN" ] || [ -L "$BRAIN/context" ]; then problem ".safe-code/ is a link"; fi
for f in "${OWN[@]}" "$TRACKER"; do
	if [ -L "$f" ]; then
		problem "$f is a link"
	elif [ ! -f "$f" ]; then
		problem "$f is missing: write it (shape in references/doc-templates.md)"
	fi
done

# ---- the lines that keep the stamp and the backups out of git ------------------------------
ADD=()       # the ones .gitignore lacks
OWN_IGNORE=0 # 1: .gitignore gets a commit of its own
if [ "$IS_GIT" -eq 1 ] && [ "$LOCAL_ONLY" -eq 0 ]; then
	for line in "/$SAVED" "/$COPIES/"; do
		if ignored --no-index -- "${line#/}"; then continue; fi
		if tr -d '\r' 2>/dev/null <.gitignore | grep -qxF -- "$line"; then
			problem ".gitignore has $line, but another rule undoes it. Find it: git check-ignore -v --no-index ${line#/}"
		else
			ADD+=("$line")
		fi
	done
fi
ours_only() { # the uncommitted change in .gitignore is these lines alone, from this run or one that stopped
	local was now rest line
	was="$(git cat-file --filters HEAD:./.gitignore 2>/dev/null && echo .)"
	now="$(cat .gitignore 2>/dev/null && echo .)"
	was="${was%.}"
	now="${now%.}"
	rest="${now#"$was"}"
	[ "$was$rest" = "$now" ] || return 1
	case "$was" in "" | *$'\n') ;; *) # the last line had no newline until ours followed it
		rest="${rest#$'\r'}"
		rest="${rest#$'\n'}"
		;;
	esac
	while IFS= read -r line || [ -n "$line" ]; do
		case "${line%$'\r'}" in "/$SAVED" | "/$COPIES/") ;; *) return 1 ;; esac
	done < <(printf '%s' "$rest")
	[ -n "$rest" ] || [ ${#ADD[@]} -gt 0 ]
}
if [ ${#ADD[@]} -gt 0 ] && [ -L .gitignore ]; then
	problem ".gitignore is a link, and git reads no rules through one: put a real file there"
elif [ "$COMMIT" -eq 1 ] && [ "$LOCAL_ONLY" -eq 0 ] && ! listed .gitignore && { [ ${#ADD[@]} -gt 0 ] || changed .gitignore; }; then
	if ours_only; then
		OWN_IGNORE=1
	elif [ ${#ADD[@]} -gt 0 ]; then
		problem ".gitignore has other uncommitted changes: name it in a --commit, and this script adds ${ADD[*]} to it"
	fi
fi
if [ "$IS_GIT" -eq 1 ] && [ "$COMMIT" -eq 1 ]; then
	for f in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
		if [ -e "$(git rev-parse --git-path "$f")" ]; then problem "a merge, rebase, cherry-pick or revert is in progress ($f): finish it first"; fi
	done
fi
refuse_if_any

# ---- is there anything new to save? ------------------------------------------------------
# .last-save closes the stamping step. A LOG.md newer than it means a new save. Otherwise
# this is a rerun: it may commit what the last save left behind, and nothing written since.
NEW=1
if [ -f "$SAVED" ] && [ ! "$BRAIN/LOG.md" -nt "$SAVED" ]; then
	NEW=0
	pending=$OWN_IGNORE
	[ ${#ADD[@]} -eq 0 ] || pending=1
	unfinished=0
	if shared "$BRAIN/LOG.md" && changed "$BRAIN/LOG.md"; then unfinished=1; fi
	for f in "${OWN[@]}" "$TRACKER" ${NOTES[@]+"${NOTES[@]}"} ${FILES[@]+"${FILES[@]}"}; do
		# while that entry is still uncommitted, a note corrected since then belongs to it
		if [ "$f" -nt "$SAVED" ] && { [ "$unfinished" -eq 0 ] || [ "$f" = "$BRAIN/SESSION.md" ] || [ "${f#"$BRAIN"/}" = "$f" ]; }; then
			problem "LOG.md has no entry for this save ($f changed after the last one)"
		fi
		case "$f" in "$BRAIN"/*) shared "$f" || continue ;; esac
		if [ "$COMMIT" -eq 1 ] && changed "$f"; then pending=1; fi
	done
	refuse_if_any
	if [ "$pending" -eq 0 ]; then
		echo "Already saved: nothing to commit. Nothing was pushed."
		exit 0
	fi
fi

# ---- check what the agent wrote ------------------------------------------------------------
pref() { # pref <section> <key>: from user-preferences.local.md, else user-preferences.md
	local f v
	for f in user-preferences.local.md user-preferences.md; do
		v="$(awk -v s="$1" -v k="$2" '
			/^## / { on = ($0 ~ "^## " s "[[:space:]]*$"); next }
			on && $0 ~ "^[-*[:space:]]*" k ":" { sub(/^[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); print; exit }
		' "$BRAIN/context/$f" 2>/dev/null)"
		case "$v" in "" | - | "<"*) ;; *)
			printf '%s\n' "$v"
			return
			;;
		esac
	done
}

PLAIN="$(awk '
	/^## / { if (entry) exit; entry = 1; next }
	entry && /^[-*[:space:]]*plain:[[:space:]]*[^[:space:]]/ { sub(/^[^:]*:[[:space:]]*/, ""); print; exit }
' "$BRAIN/LOG.md")"
[ -n "$PLAIN" ] || problem "the newest LOG.md entry has no 'plain:' line"

# one line: status, saved_at present, pending filled, next_action
IFS='|' read -r status saved_at waiting NEXT < <(awk '
	/^## / { on = /^## Last Session/; next }
	!on { next }
	/^[a-z_]+:/ { list = 0 }
	/^status:/ { status = $2 }
	/^saved_at:/ { saved_at = 1 }
	/^pending:/ { sub(/^pending:[[:space:]]*/, ""); waiting = !/^(\[\]|none)?[[:space:]]*$/; list = 1; next }
	list && /^[[:space:]]*- / { waiting = 1 }
	/^next_action:/ { sub(/^next_action:[[:space:]]*/, ""); next_action = $0 }
	END { print status "|" saved_at + 0 "|" waiting + 0 "|" next_action }
' "$BRAIN/ACTIVE.md")
case "$status" in saved | completed) ;; *) problem "ACTIVE.md Last Session needs 'status: saved' or 'status: completed'" ;; esac
[ "$saved_at" = 1 ] || problem "ACTIVE.md Last Session needs a 'saved_at:' line (this script fills it in)"
case "$NEXT" in "" | "<"*) problem "ACTIVE.md Last Session needs a next_action: the first step on resume, or none" ;; esac

open=0
while IFS= read -r line; do
	case "$line" in
	draft) problem "SESSION.md still has text under ## Drafts: apply it to the notes, then remove it there" ;;
	open) open=$((open + 1)) ;;
	file\ *)
		p="${line#file }"
		p="${p#./}"
		if [ "$COMMIT" -eq 0 ] || [ -z "$p" ] || [ -d "$p" ] || listed "$p" || ignored -- "$p"; then continue; fi
		if changed "$p"; then problem "SESSION.md says this run changed $p, but no --commit or --notes names it (add it, or take it off the task)"; fi
		;;
	esac
done < <(awk '
	/^## / { drafts = /^## Drafts[[:space:]]*$/; next }
	comment { if (/-->/) comment = 0; next }
	/^[[:space:]]*<!--/ { if (!/-->/) comment = 1; next }
	drafts && /[^[:space:]]/ { print "draft"; drafts = 0 }
	/^[[:space:]]*-[[:space:]]*\[[ ~p!]\]/ && !/Save final docs/ && !/<task>/ { print "open" }
	# the files of a finished task, separated by commas or by spaces
	/^[[:space:]]*-[[:space:]]*\[[xX]\].*files:/ {
		sub(/.*files:/, ""); sub(/ · .*/, ""); gsub(/`/, "")
		n = split($0, file, ",")
		for (i = 1; i <= n; i++) {
			gsub(/^[[:space:]]+|[[:space:]]+$/, "", file[i])
			print "file " file[i]
			words = split(file[i], word, " ")
			for (j = 1; words > 1 && j <= words; j++) print "file " word[j]
		}
	}
' "$BRAIN/SESSION.md")
if [ "$open" -gt 0 ] && [ "$waiting" != 1 ]; then
	problem "SESSION.md has $open unfinished task(s), but ACTIVE.md pending is empty"
fi

if [ "$IS_GIT" -eq 1 ] && [ "$COMMIT" -eq 1 ]; then
	for k in name email; do
		want="$(pref 'Git Identity' "$k" | tr -d '\140')"
		have="$(git config "user.$k")"
		[ "$k" != email ] || want="$(printf '%s\n' "$want" | grep -oE '[^[:space:]<>()]+@[^[:space:]<>()]+' | head -n 1)"
		[ -n "$want" ] || continue
		case "$want" in "$have" | "$have "[![:alnum:]]*) ;; *) problem "git user.$k is not the one in ## Git Identity. Fix: git config user.$k \"$want\"" ;; esac
	done
fi

# LOG.md is trimmed past 200 lines and SESSION.md is wiped; no other note shrinks by half
lines() { wc -l <"$1" | tr -d ' '; }
for f in "${OWN[@]}"; do
	copy="$COPIES/${f##*/}.saved"
	[ "$f" != "$BRAIN/SESSION.md" ] && [ -f "$copy" ] || continue
	was="$(lines "$copy")"
	now="$(lines "$f")"
	[ "$was" -ge 10 ] && [ $((now * 2)) -lt "$was" ] || continue
	[ "$f" = "$BRAIN/LOG.md" ] && [ "$was" -gt 200 ] && continue
	problem "${f##*/} went from $was to $now lines since the last save. Restore it from $copy, or move that copy away if the cut is intended"
done
refuse_if_any

# ---- commit ------------------------------------------------------------------------------------
COMMITS=()
commit_files() { # commit_files <message> <file>...: one commit of the changed ones among these files
	local msg="$1" subject="${1%%$'\n'*}" f todo=()
	shift
	for f in "$@"; do
		changed "$f" || continue
		todo+=(":(literal)$f")
		if exists "$f"; then git add -- ":(literal)$f" || return 1; fi
	done
	if [ ${#todo[@]} -eq 0 ]; then
		echo "skip: $subject (nothing left to commit)"
		return 0
	fi
	# --only leaves whatever else is staged out of the commit, and still staged
	printf '%s\n' "$msg" | git interpret-trailers --if-exists replace --trailer "Safe-Code: $VERSION" |
		LC_ALL="$USER_LC_ALL" git commit -q --only -F - -- "${todo[@]}" || return 1
	COMMITS+=("$(git log -1 --format='%h %s')")
	echo "commit: ${COMMITS[${#COMMITS[@]} - 1]}"
}
if [ ${#ADD[@]} -gt 0 ]; then
	eol=$'\n'
	case "$(head -n 1 .gitignore 2>/dev/null)" in *$'\r') eol=$'\r\n' ;; esac
	text=""
	[ -z "$(tail -c 1 .gitignore 2>/dev/null)" ] || text="$eol"
	for line in "${ADD[@]}"; do text="$text$line$eol"; done
	printf '%s' "$text" >>.gitignore || stop "Could not write .gitignore."
	echo "added to .gitignore: ${ADD[*]}"
fi
# before the stamp, so this commit is not counted as project work since the save
if [ "$OWN_IGNORE" -eq 1 ]; then
	commit_files "chore: ignore the safe-code stamp and backups" .gitignore || stop "The .gitignore commit failed: see git's message above and fix that."
fi
i=0
while [ $i -lt ${#MSGS[@]} ]; do
	group=()
	j=0
	while [ $j -lt ${#FILES[@]} ]; do
		[ "${OF[$j]}" -ne $i ] || group+=("${FILES[$j]}")
		j=$((j + 1))
	done
	commit_files "${MSGS[$i]}" "${group[@]}" || stop "The commit '${MSGS[$i]%%$'\n'*}' failed: see git's message above and fix that."
	i=$((i + 1))
done

# ---- stamp the notes -----------------------------------------------------------------------------
TODAY="$(date +%Y-%m-%d)"
rewrite() { # rewrite <file> <text>: replace it in one rename, keeping its mode
	local tmp="$COPIES/.save.tmp"
	if ! { cp -p "$1" "$tmp" && printf '%s\n' "$2" >"$tmp" && mv -f "$tmp" "$1"; }; then stop "Could not write $1."; fi
}
section() { # section <file> <heading>: its lines, without HTML comments and blank lines
	awk -v s="$2" '
		/^## / { on = ($0 ~ "^## " s); next }
		!on { next }
		comment { if (/-->/) comment = 0; next }
		/^[[:space:]]*<!--/ { if (!/-->/) comment = 1; next }
		/[^[:space:]]/' "$1"
}
stamp_date() { # today in the note's _date_ line; added under the title when there is none
	rewrite "$1" "$(awk -v d="$TODAY" '
		{ line[NR] = $0 }
		END {
			for (i = 1; i <= NR && i <= 8 && !at; i++)
				if (line[i] ~ /^_/ && sub(/<DATE>|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]( [0-9][0-9]:[0-9][0-9])?/, d, line[i])) at = i
			for (i = 1; i <= NR; i++) {
				print line[i]
				if (!at && i == 1) print "_" d "_"
			}
		}' "$1")"
}
# what the code commits decide: the sync stamp, the edited module notes, the Graveyard hashes
stamp_commit() {
	local f new head short branch at line path hash
	head="$(git rev-parse --verify -q HEAD)"
	short="$(git rev-parse --short -q --verify HEAD)"
	branch="$(git symbolic-ref --short -q HEAD)"

	at="$(grep -nE '^(last_synced_commit|last_synced_branch|context_synced_at):' "$TRACKER" | head -n 1 | cut -d: -f1)"
	rewrite "$TRACKER" "$(awk -v at="${at:-0}" -v c="${head:-none}" -v b="${branch:--}" -v d="$TODAY" '
		function stamps() { print "last_synced_commit: " c; print "last_synced_branch: " b; print "context_synced_at: " d }
		NR == at { stamps() }
		/^(last_synced_commit|last_synced_branch|context_synced_at):/ { next }
		{ print }
		!at && NR == 1 { stamps() }' "$TRACKER")"

	for f in ${NOTES[@]+"${NOTES[@]}"}; do
		case "$f" in "$BRAIN"/context/modules/*.md) ;; *) continue ;; esac
		[ -f "$f" ] && [ -n "$short" ] || continue
		rewrite "$f" "$(awk -v v="synced: $short · $TODAY" '
			/^synced:/ && !done++ { rest = match($0, / · read:.*/) ? substr($0, RSTART) : ""; print v rest; next }
			{ print }' "$f")"
	done

	f="$BRAIN/safe-refactor-code.md"
	grep -q '^- .*git revert <hash>' "$f" || return 0
	new=""
	while IFS= read -r line || [ -n "$line" ]; do
		case "$line" in "- "*"git revert <hash>"*)
			path="${line#*· }"
			path="${path%% ·*}"
			path="${path%% (*}"
			path="$(printf '%s' "${path%%:*}" | tr -d '\140')"
			hash="$(git log -1 --format=%h -- ":(literal)$path" 2>/dev/null)"
			if [ -n "$hash" ]; then line="${line/<hash>/$hash}"; else echo "no commit found for the Graveyard entry of $path"; fi
			;;
		esac
		new="$new$line"$'\n'
	done <"$f"
	rewrite "$f" "${new%$'\n'}"
}
# what a new save decides: the date lines, saved_at, and a clean SESSION.md
close_session() {
	local f carry session="$BRAIN/SESSION.md"
	for f in ACTIVE BACKLOG MEMORY safe-refactor-code; do stamp_date "$BRAIN/$f.md"; done
	rewrite "$BRAIN/ACTIVE.md" "$(awk -v t="$(date +%Y-%m-%dT%H:%M:%S%z)" '
		/^## / { on = /^## Last Session/ }
		on && /^saved_at:/ { print "saved_at: " t; next }
		{ print }' "$BRAIN/ACTIVE.md")"

	if [ -n "$(section "$session" 'Task List')" ]; then
		cp -p "$session" "$COPIES/SESSION.md.before-save" || stop "Could not copy SESSION.md."
	fi
	carry="$(section "$session" 'Carry Forward')"
	rewrite "$session" "# SESSION.md
_$TODAY $(date +%H:%M)_ · saved · run_start: -
> Temporary working memory. Wiped to this shape on every /safe-code --save.
> Resume state lives in ACTIVE.md (Last Session).

## Working Now
- none

## Task List
<!-- Written at the next run from the canonical checklist. -->

## Drafts
<!-- Empty after a save. -->

## Carry Forward
${carry:-- none}"
	for f in "${OWN[@]}"; do
		if ! shared "$f"; then cp -p "$f" "$COPIES/${f##*/}.saved" || stop "Could not copy $f."; fi
	done
}
if [ "$NEW" -eq 1 ] || [ ${#COMMITS[@]} -gt 0 ]; then
	wrong="$(bash "$HERE/tracker-status.sh" . --stale 2>/dev/null)"
	if [ -n "$wrong" ]; then
		stop "The notes are not stamped yet, because these lines are wrong:" "$wrong" "Correct them and name the notes under --notes (AGENTS.md goes in a --commit)."
	fi
	mkdir -p "$COPIES" || stop "Could not create $COPIES."
	stamp_commit
	if [ "$NEW" -eq 1 ]; then close_session; fi
	touch "$SAVED"
fi

# ---- personal journal: append only, once per save, never created ------------------------------------
if [ "$NEW" -eq 1 ]; then
	diary="$(pref 'Save Bridge' diary_path | tr -d '\140')"
	if [ -z "$diary" ]; then
		:
	elif [ "${diary#/}" = "$diary" ]; then
		echo "Save bridge: skipped (not an absolute path)"
	elif [ ! -f "$diary" ]; then
		echo "Save bridge: skipped (file not found)"
	else
		hashes=none
		if [ ${#COMMITS[@]} -gt 0 ]; then
			hashes="$(printf '%s, ' "${COMMITS[@]}")"
			hashes="${hashes%, }"
		fi
		if printf '\n## %s — %s — safe-code save\n- plain: %s\n- commits: %s\n- next: %s\n' \
			"$(date '+%Y-%m-%d %H:%M')" "${ROOT##*/}" "$PLAIN" "$hashes" "$NEXT" >>"$diary"; then
			echo "Save bridge: appended -> $diary"
		else
			echo "Save bridge: failed, the save itself goes on"
		fi
	fi
fi

# ---- commit the notes --------------------------------------------------------------------------------
own=()
for f in "${OWN[@]}" "$TRACKER" ${NOTES[@]+"${NOTES[@]}"}; do
	if shared "$f"; then own+=("$f"); fi
done
if [ "$COMMIT" -eq 0 ]; then
	echo "notes: stamped on disk, not committed (--no-commit)"
elif [ "$IS_GIT" -eq 0 ]; then
	echo "notes: stamped on disk, no git repository"
elif [ ${#own[@]} -eq 0 ]; then
	echo "notes: stamped on disk, local-only (gitignored)"
	if [ -n "$(git ls-files -- "$BRAIN")" ]; then echo "git still tracks them. To finish making them local, the user runs: git rm -r --cached .safe-code"; fi
else
	commit_files "docs: sync .safe-code session files" "${own[@]}" || stop "The notes commit failed: see git's message above and fix that."
fi

if [ "$IS_GIT" -eq 1 ]; then
	left="$(git -c core.quotePath=false status --short -- .)"
	if [ -n "$left" ]; then
		echo "left uncommitted (not named on the command line):"
		printf '%s\n' "$left" | head -n 20
		[ "$(printf '%s\n' "$left" | grep -c '')" -le 20 ] || echo "  ... and more: git status"
	fi
fi
echo "next: $NEXT"
echo "Saved locally. Nothing was pushed."
