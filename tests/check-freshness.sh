#!/usr/bin/env bash
# check.sh's tracker lines: the state of the save stamp, wrong notes, and uncommitted work.
set -eu
check="$(cd "$(dirname "$0")/.." && pwd)/skills/safe-code/scripts/check.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
mkdir -p .safe-code/context
tracker=.safe-code/context/progress-tracker.md
expect() {
    output=$(bash "$check" .)
    case "$output" in
        *"tracker: $1"*) echo "ok $1";;
        *) echo "missing tracker: $1"; exit 1;;
    esac
}
expect unstamped
echo 'last_synced_commit: deadbee' > "$tracker"
expect unknown
git init -q
git config user.name Tester
git config user.email test@example.org
git commit --allow-empty -qm initial
stamp=$(git rev-parse --short HEAD)
echo "last_synced_commit: $stamp" > "$tracker"
expect aligned

# Only commits that touch the project count, whatever their message says.
git add "$tracker"
git commit -qm 'docs: notes'
expect aligned
echo code > app
git add app
git commit -qm 'feat: app' -m 'Safe-Code: 5.1.2'
expect '1 commit(s) outside .safe-code/ since the last save'
[[ "$output" != *'[warn] tracker'* ]]
echo 'ok ordinary commits are not a warning'

echo 'last_synced_commit: --all' > "$tracker"
expect invalid
echo "last_synced_commit: $stamp" > "$tracker"
echo "last_synced_commit: $stamp" >> "$tracker"
expect invalid
mv "$tracker" old
ln -s ../../old "$tracker"
expect unsafe
rm "$tracker" old
echo 'last_synced_commit: deadbeefdeadbeef' > "$tracker"
expect unknown

# A wrong note is a warning that names it, in check.sh as in the session brief.
echo "last_synced_commit: $(git rev-parse HEAD)" > "$tracker"
echo '- entry point: app/ and ./app.' > .safe-code/context/architecture.md
echo plain > keep.txt
printf -- '- read keep.txt first\n' > .safe-code/context/code-standards.md
git add keep.txt
git commit -qm keep
echo "last_synced_commit: $(git rev-parse HEAD)" > "$tracker"
git rm -q keep.txt
git commit -qm gone
output=$(bash "$check" .)
[[ "$output" == *'[warn] .safe-code/context/code-standards.md:1 names keep.txt, which is gone since the last save'* ]]
brief=$(bash "$(dirname "$check")/save-reminder.sh" --plain . </dev/null)
[[ "$brief" == *'Likely wrong: .safe-code/context/code-standards.md:1 names keep.txt'* ]]
echo 'ok check and brief name the same note'

mkdir -p .safe-code/security
echo fixture > .safe-code/security/demo.md
git add -f .safe-code/security/demo.md
rc=0
bash "$check" . >/dev/null || rc=$?
test "$rc" = 1
echo "ok existing hard failure"
git reset -q HEAD -- .safe-code/security/demo.md

helper="$(dirname "$check")/tracker-status.sh"
workspace() { bash "$helper" . --workspace; }
check_has() {
    output=$(bash "$check" .)
    case "$output" in
        *"$1"*) echo "ok check $1";;
        *) echo "missing in check: $1"; exit 1;;
    esac
}
test -z "$(workspace)"
git checkout -qb first
echo 'last_synced_branch: first' >> "$tracker"
test -z "$(workspace)"
git checkout -qb second
check_has 'Branch differs'
git checkout -q --detach HEAD
check_has 'Branch detached'
git checkout -q first
echo 'last_synced_branch: first' >> "$tracker"
check_has 'Branch marker invalid'
echo "last_synced_commit: $stamp" > "$tracker"
echo ignored >> .git/info/exclude
touch ignored
echo one > staged
git add staged
echo two >> staged
touch $'private-name\nmore'
test "$(workspace)" = 'Working tree: 1 staged, 1 unstaged, 1 untracked'
check_has '1 staged, 1 unstaged, 1 untracked'
echo 'ok workspace counts and ignored paths'
