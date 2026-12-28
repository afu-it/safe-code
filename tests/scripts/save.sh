# shellcheck shell=bash
# save.sh fixtures. Sourced by run.sh, which provides mkrepo, brain, commit, run, t, has.
SAVE="$SK/save.sh"

# project [ignore line]...: a saved brain with history and a bare origin. Extra arguments
# are added to .gitignore before the first commit.
project() {
	mkrepo
	git config user.name test
	git config user.email test@example.com
	git config commit.gpgsign false
	git config push.default current
	brain
	for line in "$@"; do printf '%s\n' "$line" >>.gitignore; done
	mkdir -p src/old .safe-code/context/modules
	printf 'v1\n' >src/old/x.ts
	for f in a b foreign gone; do printf 'v1\n' >"src/$f.ts"; done
	printf '# ACTIVE.md\n_2020-01-01_\n\n## Last Session\nstatus: completed\nsaved_at: 2020-01-01T00:00:00\ncompleted: all\npending: []\nnext_action: none\n' >.safe-code/ACTIVE.md
	printf '# LOG.md\n> Newest at top.\n\n---\n\n## 2020-01-01 10:00\ntype: init\nplain: first save.\n' >.safe-code/LOG.md
	printf '# BACKLOG.md\n_2020-01-01 (save 1)_\n\n## High\n' >.safe-code/BACKLOG.md
	i=0
	while [ $i -lt 20 ]; do
		printf -- '- [ ] item %s\n' $i >>.safe-code/BACKLOG.md
		i=$((i + 1))
	done
	printf '# safe-refactor-code.md\n\n## Graveyard\n<!-- - <date> · <path> · restore: git revert <hash> -->\n' >.safe-code/safe-refactor-code.md
	printf '# src\ncovers: src/\nsynced: 0000000 · 2020-01-01 · read: full\n' >.safe-code/context/modules/src.md
	commit
	printf '# Progress Tracker\nlast_synced_commit: %s\nlast_synced_branch: old\ncontext_synced_at: 2020-01-01\n\n## Open Questions\n- None yet.\n' "$(git rev-parse HEAD)" >.safe-code/context/progress-tracker.md
	commit "docs: stamp"
	find .safe-code -type f -exec touch -t 202001010000 {} +
	touch -t 202001010001 .safe-code/.last-save
	g init -q --bare "$D.origin"
	git remote add origin "$D.origin"
	git push -q origin main
	ORIGIN0="$(git --git-dir="$D.origin" for-each-ref)"
}
log_entry() { # the newest entry goes on top
	{
		printf '# LOG.md\n> Newest at top.\n\n---\n\n## 2026-01-02 10:00\ntype: bugfix\nplain: %s\n\n' "$1"
		sed -n '/^## /,$p' .safe-code/LOG.md
	} >log.tmp && mv log.tmp .safe-code/LOG.md
}
active() { # active <status> <next action> [pending line]...
	{
		printf '# ACTIVE.md\n_2020-01-01_\n\n## Last Session\nstatus: %s\nsaved_at: -\ncompleted:\n  - empty names\n' "$1"
		if [ $# -gt 2 ]; then printf 'pending:\n  - %s\n' "$3"; else printf 'pending: []\n'; fi
		printf 'next_action: %s\n' "$2"
	} >.safe-code/ACTIVE.md
}
# written: one session's work and the notes an agent writes before it runs the script
written() {
	printf 'v2\n' >src/a.ts
	printf 'v2\n' >src/b.ts
	printf 'someone else\n' >src/foreign.ts
	log_entry "names may now be empty."
	active saved "wire the uploader" "wire the uploader"
	printf '# SESSION.md\n_2020-01-01_ · run_start: abc\n\n## Task List\n- [x] empty names · type: fix · files: src/a.ts\n- [x] tidy · type: refactor · files: src/b.ts · check: npm test\n- [ ] wire the uploader\n\n## Drafts\n<!-- Draft updates. -->\n\n## Carry Forward\n- ask about the logo\n' >.safe-code/SESSION.md
	printf '# architecture\n- names may be empty\n' >.safe-code/context/architecture.md
}
save() { run "$SAVE" "$@"; }
save_all() { save --commit "fix: allow an empty name" src/a.ts --commit "refactor: tidy b" src/b.ts --notes .safe-code/context/architecture.md .safe-code/context/modules/src.md; }
state() { # everything a refusal must leave alone
	{
		git rev-parse HEAD
		git ls-files -s
		git status --porcelain
		find . -path ./.git -prune -o -type f -exec cksum {} + | LC_ALL=C sort
	} 2>/dev/null | cksum
}
subjects() { git log --reverse --format=%s "$1..HEAD"; }
names() { git show --format= --name-only "$1" | LC_ALL=C sort | tr '\n' ' '; }
field() { sed -n "s/^$1:[[:space:]]*//p" "$2" | head -n 1; }
# refused <name> <pattern> [save args]...: exit 2, the reason, and nothing changed
refused() {
	local name="$1" why="$2" before
	shift 2
	before="$(state)"
	save "$@"
	t "save refuses: $name" test "$RC" -eq 2
	t "save refuses: $name -> says why" has "$LAST_OUT" "$why"
	t "save refuses: $name -> nothing changed" same "$(state)" "$before"
}

# =============================================================================
section "save.sh"

# V1: a whole save on a tracked brain, with someone else's work in the same checkout
project
H0="$(git rev-parse HEAD)"
written
printf 'staged by someone else\n' >src/staged.ts
git add src/staged.ts
save_all
t "save: exit 0" test "$RC" -eq 0
t "save: one commit per group, notes last" same "$(subjects "$H0" | tr '\n' '|')" "fix: allow an empty name|refactor: tidy b|docs: sync .safe-code session files|"
t "save: first commit holds its own file only" same "$(names HEAD~2)" "src/a.ts "
t "save: second commit holds its own file only" same "$(names HEAD~1)" "src/b.ts "
t "save: notes commit holds the notes only" hasnt "$(names HEAD | tr ' ' '\n' | grep .)" '^[^.]'
t "save: all six session files are in the notes commit" same "$(names HEAD | tr ' ' '\n' | grep -cE '^\.safe-code/(ACTIVE|SESSION|LOG|BACKLOG|MEMORY|safe-refactor-code)\.md$')" 6
t "save: every commit carries the skill version" same "$(git log --format='%(trailers:key=Safe-Code,valueonly)' "$H0..HEAD" | grep -c "^$(sed -nE 's/^version: "(.*)"/\1/p' "$SK/../SKILL.md")$")" 3
t "save: someone else's edit stays uncommitted" same "$(git status --porcelain src/foreign.ts)" " M src/foreign.ts"
t "save: someone else's staged file stays staged" same "$(git status --porcelain src/staged.ts)" "A  src/staged.ts"
t "save: reports what it left" has "$LAST_OUT" 'src/foreign\.ts'
t "save: stamp is the last code commit" same "$(git rev-parse "$(field last_synced_commit .safe-code/context/progress-tracker.md)")" "$(git rev-parse HEAD~1)"
t "save: stamp names the branch" same "$(field last_synced_branch .safe-code/context/progress-tracker.md)" main
t "save: stamp carries today" same "$(field context_synced_at .safe-code/context/progress-tracker.md)" "$(date +%Y-%m-%d)"
t "save: module note re-stamped, its other fields kept" has "$(field synced .safe-code/context/modules/src.md)" "^$(git rev-parse --short HEAD~1).* · $(date +%Y-%m-%d) · read: full$"
t "save: saved_at filled in" has "$(field saved_at .safe-code/ACTIVE.md)" "^$(date +%Y-%m-%d)T"
t "save: date line refreshed, the rest of it kept" has "$(sed -n 2p .safe-code/BACKLOG.md)" "^_$(date +%Y-%m-%d) \(save 1\)_$"
t "save: date line added where a note had none" has "$(sed -n 1,3p .safe-code/MEMORY.md)" "^_$(date +%Y-%m-%d)_$"
t "save: SESSION.md wiped" hasnt "$(cat .safe-code/SESSION.md)" 'empty names'
t "save: Carry Forward kept" has "$(cat .safe-code/SESSION.md)" '^- ask about the logo$'
t "save: the wiped SESSION.md can be recovered" grep -q 'empty names' .safe-code/backups/SESSION.md.before-save
t "save: nothing pushed" same "$(git --git-dir="$D.origin" for-each-ref)" "$ORIGIN0"
t "save: next action reported" has "$LAST_OUT" 'wire the uploader'
hook
t "save: the next session starts with no reminder" not json_has "$LAST_OUT" systemMessage

save --help
t "save --help: the whole contract and no code" same "$RC $(printf '%s\n' "$LAST_OUT" | tail -n 1)" "0 Nothing is ever pushed, and a commit hook is never bypassed."

# V2: rerun
H1="$(git rev-parse HEAD)"
S1="$(state)"
save_all
t "save again: exit 0, already saved" has "$RC $LAST_OUT" '^0 .*[Aa]lready saved'
t "save again: nothing changed" same "$(state)" "$S1"
touch -t 203001010000 src/foreign.ts
refused "new work with no new LOG.md entry" 'LOG\.md has no entry' --commit "feat: x" src/foreign.ts

# V3: a note left off the command line is reported, and the same command plus it finishes the job
project
written
save --commit "fix: a" src/a.ts --commit "refactor: b" src/b.ts
t "save: an unlisted note is not staged" has "$(git status --porcelain)" 'architecture\.md'
t "save: an unlisted note is reported" has "$LAST_OUT" 'architecture\.md'
H1="$(git rev-parse HEAD)"
save --commit "fix: a" src/a.ts --commit "refactor: b" src/b.ts --notes .safe-code/context/architecture.md
t "save: rerun with the note -> one more commit" same "$RC $(subjects "$H1")" "0 docs: sync .safe-code session files"
t "save: rerun with the note -> brain clean" same "$(git status --porcelain .safe-code)" ""

# V4: refusals. Each starts from a save that would otherwise go through.
project
written
cp .safe-code/SESSION.md "$WORK/session"
cp .safe-code/ACTIVE.md "$WORK/active"
cp .safe-code/LOG.md "$WORK/log"
back() {
	cp "$WORK/session" .safe-code/SESSION.md
	cp "$WORK/active" .safe-code/ACTIVE.md
	cp "$WORK/log" .safe-code/LOG.md
}
A=(--commit "fix: a" src/a.ts --commit "refactor: b" src/b.ts --notes .safe-code/context/architecture.md)
sed 's/^<!-- Draft.*/- draft: names may be empty/' "$WORK/session" >.safe-code/SESSION.md
refused "drafts not applied" 'Drafts' "${A[@]}"
back
sed 's#files: src/b.ts#files: src/a.ts src/b.ts#' "$WORK/session" >.safe-code/SESSION.md
refused "a file left out of a space-separated list" 'src/b\.ts.*no --commit' --commit "fix: a" src/a.ts --notes .safe-code/context/architecture.md
back
refused "a finished task's file left out" 'src/b\.ts.*no --commit' --commit "fix: a" src/a.ts --notes .safe-code/context/architecture.md
refused "a folder" 'src is a folder' --commit "fix: a" src
rm -r src/old
refused "a deleted folder" 'src/old is a folder' "${A[@]}" --commit "refactor: c" src/old
git checkout -q -- src/old
refused "a path from the disk root" 'relative to the project root' "${A[@]}" --commit "fix: c" "$D/src/foreign.ts"
refused "a path that never existed" 'src/typo\.ts' "${A[@]}" --commit "fix: c" src/typo.ts
refused "a path outside the project" 'outside' "${A[@]}" --commit "fix: c" ../x.ts
refused "one file in two commits" 'src/a\.ts.*two' "${A[@]}" --commit "fix: c" src/a.ts
refused "a note in a code commit" 'architecture\.md.*--notes' --commit "fix: a" src/a.ts .safe-code/context/architecture.md --commit "b: b" src/b.ts
refused "a code file among the notes" 'src/a\.ts' "${A[@]}" --notes src/a.ts
refused "a commit with no files" 'names no file' "${A[@]}" --commit "fix: c"
refused "an unknown option" 'unknown option' "${A[@]}" --push
printf 'secret\n' >ignored.log
printf 'ignored.log\n' >>.git/info/exclude
refused "an ignored file" 'ignored\.log is ignored' "${A[@]}" --commit "chore: c" ignored.log
grep -v '^plain:' "$WORK/log" >.safe-code/LOG.md
refused "a LOG.md entry with no plain line" 'plain:' "${A[@]}"
back
sed 's/^next_action:.*/next_action:/' "$WORK/active" >.safe-code/ACTIVE.md
refused "no next_action" 'next_action' "${A[@]}"
active saved "wire the uploader"
refused "an unfinished task missing from ACTIVE.md" 'pending' "${A[@]}"
back
printf '\n## Git Identity\n- name: test\n- email: other@example.com\n' >>.safe-code/context/user-preferences.md
refused "the wrong commit identity" 'user\.email' "${A[@]}"
printf '\n## Git Identity\n- name: test user\n' >.safe-code/context/user-preferences.md
refused "a commit name that is only part of the right one" 'user\.name' "${A[@]}"
printf '\n## Git Identity\n- name: `test` (the handle)\n- email: other@example.com\n' >.safe-code/context/user-preferences.md
printf '\n## Git Identity\n- email: `test@example.com` (work)\n' >.safe-code/context/user-preferences.local.md
cp .safe-code/context/user-preferences.md "$WORK/prefs"
printf '/.safe-code/context/user-preferences.local.md\n' >>.git/info/exclude
save "${A[@]}"
t "save: the local identity wins over the shared one" test "$RC" -eq 0

project
written
git rev-parse HEAD >.git/MERGE_HEAD
refused "a merge in progress" 'merge' "${A[@]}"
rm .git/MERGE_HEAD
mv .safe-code/LOG.md "$WORK/log"
refused "a missing session file" 'LOG\.md is missing' "${A[@]}"
ln -s "$WORK/log" .safe-code/LOG.md
refused "a linked session file" 'LOG\.md is a link' "${A[@]}"
mkrepo
g commit -q --allow-empty -m init
refused "a project with no brain" 'no \.safe-code' --notes x

# V5: a commit fails halfway: no stamp, and the same command finishes the job later
project
H0="$(git rev-parse HEAD)"
written
printf '#!/bin/sh\n! git diff --cached --name-only | grep -q "src/b.ts"\n' >.git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
save_all
t "save: failing pre-commit hook -> exit 1" test "$RC" -eq 1
t "save: failing hook -> the commit before it stays" same "$(subjects "$H0")" "fix: allow an empty name"
t "save: failing hook -> no stamp" same "$(field last_synced_branch .safe-code/context/progress-tracker.md)" old
t "save: failing hook -> SESSION.md kept" grep -q 'empty names' .safe-code/SESSION.md
rm .git/hooks/pre-commit
save_all
t "save: rerun after the failure -> no commit twice" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 fix: allow an empty name|refactor: tidy b|docs: sync .safe-code session files|"

# V5b: the notes commit itself fails, after the stamp and the wipe
project
H0="$(git rev-parse HEAD)"
written
printf '#!/bin/sh\n! git diff --cached --name-only | grep -q "^.safe-code/"\n' >.git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
save_all
t "save: failing notes commit -> exit 1" test "$RC" -eq 1
hook
t "save: failing notes commit -> the next session is told" json_has "$LAST_OUT" systemMessage
rm .git/hooks/pre-commit
printf 'fixed for the hook\n' >>.safe-code/MEMORY.md
touch -t 203001010000 .safe-code/MEMORY.md
save_all
t "save: rerun with the note corrected -> one notes commit" same "$RC $(subjects "$H0" | grep -c '^docs: sync')" "0 1"
t "save: rerun with the note corrected -> brain clean" same "$(git status --porcelain .safe-code)" ""
t "save: rerun -> the SESSION.md copy is still the full one" grep -q 'empty names' .safe-code/backups/SESSION.md.before-save

# V6: gitignored brain: code is committed, notes are stamped on disk only
project /.safe-code/
H0="$(git rev-parse HEAD)"
written
save_all
t "save: gitignored brain -> code commits only" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 fix: allow an empty name|refactor: tidy b|"
t "save: gitignored brain -> stamped on disk" same "$(git rev-parse "$(field last_synced_commit .safe-code/context/progress-tracker.md)")" "$(git rev-parse HEAD)"
t "save: gitignored brain -> says so" has "$LAST_OUT" 'local-only'
t "save: gitignored brain -> copies kept" test -f .safe-code/backups/BACKLOG.md.saved
hook
t "save: gitignored brain -> no reminder" not json_has "$LAST_OUT" systemMessage
save_all
t "save: gitignored brain, again -> already saved" has "$LAST_OUT" '[Aa]lready saved'
touch -t 202001010001 .safe-code/.last-save
printf '# BACKLOG.md\n_2026-01-02_\n' >.safe-code/BACKLOG.md
refused "a note that lost most of its lines" 'BACKLOG\.md went from 24 to 2 lines' --notes .safe-code/context/architecture.md
mv .safe-code/backups/BACKLOG.md.saved "$WORK/"
save
t "save: the cut was intended -> goes through once the copy is moved" test "$RC" -eq 0

# V6b: ignored but still tracked counts as local-only too
project
printf '/.safe-code/\n' >>.gitignore
commit "chore: local brain"
H0="$(git rev-parse HEAD)"
written
save_all
t "save: ignored but tracked brain -> no notes commit" same "$(subjects "$H0" | grep -c 'docs:')" 0
t "save: ignored but tracked brain -> prints the untrack command" has "$LAST_OUT" 'git rm -r --cached \.safe-code'

# V7: team mode: per-developer files stay out, shared notes go in
project /.safe-code/ACTIVE.md /.safe-code/SESSION.md /.safe-code/LOG.md /.safe-code/MEMORY.md /.safe-code/safe-refactor-code.md
written
save_all
t "save: team mode -> only shared notes committed" same "$RC $(names HEAD)" "0 .safe-code/BACKLOG.md .safe-code/context/architecture.md .safe-code/context/modules/src.md .safe-code/context/progress-tracker.md "

# V8: --no-commit, then the same save on a branch
project
H0="$(git rev-parse HEAD)"
written
save --no-commit
t "save --no-commit: HEAD unchanged" same "$RC $(git rev-parse HEAD)" "0 $H0"
t "save --no-commit: notes stamped" same "$(field last_synced_branch .safe-code/context/progress-tracker.md)" main
g switch -qc setup
save_all
t "save: commits what --no-commit left" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 fix: allow an empty name|refactor: tidy b|docs: sync .safe-code session files|"

# V9: a first commit, odd file names, a deleted file, a message with a body
mkrepo
git config user.name test
git config user.email test@example.com
brain
mkdir -p src
printf 'x\n' >'src/[id] page.ts'
printf 'x\n' >'src/i page.ts'
log_entry "set up."
active completed none
printf '# SESSION.md\n## Drafts\n' >.safe-code/SESSION.md
save --commit "feat: page

Reads the id from the path." 'src/[id] page.ts' --commit "docs: entry point" AGENTS.md .gitignore --notes .safe-code/context/*.md
t "save: first commit in a new repository" same "$RC $(git log --reverse --format=%s | tr '\n' '|')" "0 feat: page|docs: entry point|docs: sync .safe-code session files|"
t "save: brackets and spaces in a name are taken literally" same "$(names HEAD~2)" "src/[id] page.ts "
t "save: the body stays, the trailer follows it" has "$(git log -1 --format=%B HEAD~2 | tr '\n' '~')" '^feat: page~~Reads the id from the path\.~~Safe-Code: '

project
written
rm src/gone.ts
git rm -qf src/b.ts
printf -- '- 2026-01-02 · src/gone.ts (whole file) · why: unused · evidence: rg · restore: git revert <hash>\n' >>.safe-code/safe-refactor-code.md
save --commit "fix: a" src/a.ts --commit "refactor: remove dead files" src/gone.ts src/b.ts --notes .safe-code/context/architecture.md
t "save: deleted files are committed as deletions" same "$RC $(git show --format= --name-status HEAD~1 | tr '\t\n' ' |')" "0 D src/b.ts|D src/gone.ts|"
t "save: Graveyard entry gets the commit that removed the file" has "$(tail -n 1 .safe-code/safe-refactor-code.md)" "git revert $(git rev-parse --short HEAD~1)"
t "save: the format example in the note is left alone" grep -q '^<!-- .*git revert <hash>' .safe-code/safe-refactor-code.md
save --commit "fix: a" src/a.ts --commit "refactor: remove dead files" src/gone.ts src/b.ts --notes .safe-code/context/architecture.md
t "save again after a deletion: already saved" has "$RC $LAST_OUT" '^0 .*[Aa]lready saved'

# V10: a note still names a file this save removes: code is committed, the stamp waits
project
written
printf '# architecture\n- uploads: src/gone.ts\n' >.safe-code/context/architecture.md
commit "docs: old note"
H0="$(git rev-parse HEAD)"
printf 'v3\n' >src/a.ts
rm src/gone.ts
R=(--commit "fix: a" src/a.ts src/b.ts --commit "refactor: drop it" src/gone.ts --notes .safe-code/context/architecture.md)
sed 's/^\(last_synced_commit:\).*/\1 '"$H0"'/' .safe-code/context/progress-tracker.md >tr.tmp && mv tr.tmp .safe-code/context/progress-tracker.md
save "${R[@]}"
t "save: a note names a removed file -> exit 1, names the line" has "$RC $LAST_OUT" 'architecture\.md:2 names src/gone\.ts'
t "save: a note names a removed file -> no stamp" same "$RC $(field last_synced_branch .safe-code/context/progress-tracker.md)" "1 old"
printf '# architecture\n- uploads: src/a.ts\n' >.safe-code/context/architecture.md
save "${R[@]}"
t "save: note corrected -> the same command finishes" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 fix: a|refactor: drop it|docs: sync .safe-code session files|"

# V11: the personal journal gets one block, and is never created
project
written
printf '\n## Save Bridge\n- diary_path: %s\n' "$WORK/diary.md" >>.safe-code/context/user-preferences.md
A=(--commit "fix: a" src/a.ts --commit "refactor: b" src/b.ts --notes .safe-code/context/architecture.md .safe-code/context/user-preferences.md)
save "${A[@]}"
t "save: journal missing -> skipped, not created" has "$LAST_OUT" 'Save bridge: skipped \(file not found\)'
t "save: journal missing -> not created" test ! -e "$WORK/diary.md"
printf 'mine\n' >"$WORK/diary.md"
project
written
printf '\n## Save Bridge\n- diary_path: %s\n' "$WORK/diary.md" >>.safe-code/context/user-preferences.md
save "${A[@]}"
save "${A[@]}"
t "save: journal gets one block across two runs" same "$(grep -c 'safe-code save' "$WORK/diary.md")" 1
t "save: journal block has the recap, a hash and the next step" has "$(tr '\n' '~' <"$WORK/diary.md")" "^mine~.*- plain: names may now be empty\.~- commits: $(git rev-parse --short HEAD~2) fix: a, .*~- next: wire the uploader"

project
written
printf '\n## Save Bridge\n- diary_path: AGENTS.md\n' >>.safe-code/context/user-preferences.md
save "${A[@]}"
t "save: journal path not absolute -> skipped" has "$LAST_OUT" 'Save bridge: skipped \(not an absolute path\)'
t "save: journal path not absolute -> file untouched" same "$(git status --porcelain AGENTS.md)" ""

# V12: from a subfolder, and with no git at all
project
written
LAST_OUT="$(cd src && "$SH" "$SAVE" --commit "fix: a" src/a.ts --commit "refactor: b" src/b.ts --notes .safe-code/context/architecture.md 2>&1)"
t "save: run from a subfolder -> the same project" has "$LAST_OUT" 'refactor: b'
N=$((N + 1))
D="$WORK/r$N"
mkdir -p "$D" && cd "$D" || exit 2
brain
log_entry "no git here."
active completed none
printf '# SESSION.md\n## Drafts\n' >.safe-code/SESSION.md
save
t "save: no git -> notes stamped on disk" same "$RC $(field context_synced_at .safe-code/context/progress-tracker.md)" "0 $(date +%Y-%m-%d)"
refused "commits with no git" 'no git repository' --commit "fix: a" AGENTS.md

# V13: a .gitignore from before the stamp and the backups existed gets the missing lines,
# in a commit of its own that lands before the stamp
STAMP_LINE=/.safe-code/.last-save
COPIES_LINE=/.safe-code/backups/
BOTH_LINES="$STAMP_LINE|$COPIES_LINE|"
old_ignore() { # old_ignore <text>: a project whose committed .gitignore is this text, ready to save
	project
	if [ -n "$1" ]; then printf '%b' "$1" >.gitignore; else rm .gitignore; fi
	g commit -qm "chore: old ignore file" -- .gitignore
	written
	H0="$(git rev-parse HEAD)"
}
ignore_text() { tr '\r\n' '~|' <.gitignore; }
WANT="chore: ignore the safe-code stamp and backups|fix: allow an empty name|refactor: tidy b|docs: sync .safe-code session files|"

old_ignore 'node_modules/\n/.safe-code/context/current-issues.md\n'
save_all
t "save: ignore lines missing -> added in their own commit" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 $WANT"
t "save: ignore lines missing -> exactly those two at the end" same "$(ignore_text)" "node_modules/|/.safe-code/context/current-issues.md|$BOTH_LINES"
t "save: ignore lines missing -> that commit holds .gitignore only" same "$(names HEAD~3)" ".gitignore "
t "save: ignore lines missing -> said in one line" same "$(printf '%s\n' "$LAST_OUT" | grep -c 'added to \.gitignore: /\.safe-code/\.last-save /\.safe-code/backups/$')" 1
t "save: ignore lines missing -> the stamp and the copies stay out of git status" same "$(git status --porcelain .safe-code .gitignore)" ""
t "save: ignore lines missing -> the save is not drift of its own" same "$("$SH" "$SK/tracker-status.sh" .)" aligned
S1="$(state)"
save_all
t "save: ignore lines missing, again -> already saved, nothing changed" same "$RC $(printf '%s' "$LAST_OUT" | grep -c 'Already saved') $(state)" "0 1 $S1"
printf 'node_modules/\n' >.gitignore
g commit -qm "chore: lines lost" -- .gitignore
save_all
t "save: ignore lines lost since the last save -> added by the rerun" same "$RC $(ignore_text) $(git status --porcelain .safe-code .gitignore)" "0 node_modules/|$BOTH_LINES "

old_ignore 'backups/\n'
save_all
t "save: one line missing -> only that one is added" same "$RC $(ignore_text)" "0 backups/|$STAMP_LINE|"

old_ignore ''
save_all
t "save: no .gitignore -> created with the two lines" same "$RC $(ignore_text) $(subjects "$H0" | tr '\n' '|')" "0 $BOTH_LINES $WANT"

old_ignore 'node_modules/\ndist'
save_all
t "save: no newline at the end of .gitignore -> the last rule survives" same "$RC $(ignore_text)" "0 node_modules/|dist|$BOTH_LINES"

old_ignore 'node_modules/\r\ndist'
save_all
t "save: CRLF .gitignore -> CRLF lines" same "$RC $(ignore_text)" "0 node_modules/~|dist~|$STAMP_LINE~|$COPIES_LINE~|"
t "save: CRLF .gitignore -> git reads the lines" same "$(git status --porcelain .safe-code .gitignore)" ""

# the user's own edit is never committed unnamed
old_ignore 'node_modules/\n'
printf 'mine/\n' >>.gitignore
refused "a .gitignore edit it was not told about" '\.gitignore has other uncommitted changes.*--commit' "${A[@]}"
save "${A[@]}" --commit "chore: ignore mine" .gitignore
t "save: the same edit, named -> the lines go in that commit" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 fix: a|refactor: b|chore: ignore mine|docs: sync .safe-code session files|"
t "save: the same edit, named -> edit and lines are both committed" same "$(git show HEAD~1:.gitignore | tr '\n' '|')" "node_modules/|mine/|$BOTH_LINES"
project
written
printf 'mine/\n' >>.gitignore
save "${A[@]}"
t "save: .gitignore edited, no line missing -> left uncommitted and reported" has "$RC$(git status --porcelain .gitignore) $LAST_OUT" '^0 M \.gitignore'
t "save: .gitignore edited, no line missing -> reported" has "$LAST_OUT" '^ M \.gitignore'
old_ignore ''
printf 'mine/\n' >.gitignore
refused "a new .gitignore it was not told about" '\.gitignore has other uncommitted changes' "${A[@]}"

# notes that stay local need no lines
old_ignore '/.safe-code/\n'
save_all
t "save: whole notes folder ignored -> nothing added" same "$RC $(ignore_text) $(subjects "$H0" | tr '\n' '|')" "0 /.safe-code/| fix: allow an empty name|refactor: tidy b|"

old_ignore '/.safe-code/ACTIVE.md\n/.safe-code/SESSION.md\n/.safe-code/LOG.md\n/.safe-code/MEMORY.md\n/.safe-code/safe-refactor-code.md\n'
git rm -q --cached .safe-code/ACTIVE.md .safe-code/SESSION.md .safe-code/LOG.md .safe-code/MEMORY.md .safe-code/safe-refactor-code.md
g commit -qm "chore: team mode"
H0="$(git rev-parse HEAD)"
save_all
t "save: team mode, lines missing -> added in their own commit" same "$RC $(subjects "$H0" | tr '\n' '|')" "0 $WANT"
t "save: team mode, lines missing -> no local file in git status" same "$(git status --porcelain .safe-code)" ""

# a run that stopped after the write is finished by the next one
old_ignore '*.log\n[Bb]in/\ndist'
save --no-commit
t "save --no-commit: lines added on disk, HEAD unchanged" same "$RC $(git rev-parse HEAD) $(ignore_text)" "0 $H0 *.log|[Bb]in/|dist|$BOTH_LINES"
save_all
t "save: commits the lines --no-commit left" same "$RC $(subjects "$H0" | tr '\n' '|') $(ignore_text)" "0 $WANT *.log|[Bb]in/|dist|$BOTH_LINES"
old_ignore 'node_modules/\n'
printf '#!/bin/sh\n! git diff --cached --name-only | grep -qx .gitignore\n' >.git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
save_all
t "save: failing hook on the .gitignore commit -> exit 1, no stamp" same "$RC $(field last_synced_branch .safe-code/context/progress-tracker.md)" "1 old"
rm .git/hooks/pre-commit
save_all
t "save: rerun after that hook -> committed, no line twice" same "$RC $(subjects "$H0" | tr '\n' '|') $(ignore_text)" "0 $WANT node_modules/|$BOTH_LINES"

# a package with its own notes gets its own .gitignore; the one above it is not touched
old_ignore 'node_modules/\n'
mkdir pkg
git mv .safe-code pkg/.safe-code
mv .safe-code/.last-save pkg/.safe-code/ 2>/dev/null
rm -rf .safe-code
g commit -qm "chore: move the notes" -- . ':(exclude)src'
cd pkg || exit 2
printf 'v1\n' >x.ts
save --commit "feat: x" x.ts --notes .safe-code/context/architecture.md
t "save: package notes -> the package's own .gitignore" same "$(ignore_text) $(names HEAD~2)" "$BOTH_LINES pkg/.gitignore "
t "save: package notes -> the .gitignore above is left alone" same "$(tr '\n' '|' <../.gitignore)" "node_modules/|"

# the line is there but git tracks the stamp already: check.sh warns, the save goes on
project
g add -f .safe-code/.last-save
g commit -qm "chore: tracked stamp"
written
save_all
t "save: tracked stamp file -> saved, no line added" same "$RC $(git status --porcelain .gitignore)" "0 "

# states no added line can fix
old_ignore 'node_modules/\n'
printf 'node_modules/\n/.safe-code/.last-save\n/.safe-code/backups/\n!/.safe-code/.last-save\n' >.gitignore
g commit -qm "chore: keep the stamp" -- .gitignore
refused "a rule that undoes the line" 'has /\.safe-code/\.last-save, but another rule undoes it' "${A[@]}"
old_ignore ''
printf 'node_modules/\n' >"$WORK/shared-ignore"
ln -s "$WORK/shared-ignore" .gitignore
refused "a linked .gitignore" '\.gitignore is a link' "${A[@]}"
