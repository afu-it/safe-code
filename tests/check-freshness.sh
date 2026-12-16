#!/usr/bin/env bash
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
git config user.email test@example.invalid
git commit --allow-empty -qm initial
stamp=$(git rev-parse --short HEAD)
echo "last_synced_commit: $stamp" > "$tracker"
expect aligned
git commit --allow-empty -qm changed
expect review
echo 'last_synced_commit: --all' > "$tracker"
expect invalid
echo "last_synced_commit: $stamp" >> "$tracker"
expect invalid
mv "$tracker" old
ln -s ../../old "$tracker"
expect unsafe
rm "$tracker"
echo "last_synced_commit: $stamp" > "$tracker"
git checkout -q --detach "$stamp"
git commit --allow-empty -qm save -m 'Safe-Code: 5.1.2'
expect save-only
git commit --allow-empty -qm 'Safe-Code: 5.1.2' -m 'ordinary change'
expect review
ahead=$(git rev-parse HEAD)
git checkout -q --detach "$stamp"
echo "last_synced_commit: $ahead" > "$tracker"
expect non-ancestor
git commit --allow-empty -qm divergent
expect non-ancestor
echo 'last_synced_commit: deadbeefdeadbeef' > "$tracker"
expect unknown
echo "last_synced_commit: $stamp" > "$tracker"
mkdir -p .safe-code/security
echo fixture > .safe-code/security/demo.md
git add -f .safe-code/security/demo.md
rc=0
bash "$check" . >/dev/null || rc=$?
test "$rc" = 1
echo "ok existing hard failure"

# A session brief should agree with check.sh even when history is ambiguous.
hook="$(dirname "$check")/save-reminder.sh"
brief_has() {
    reply=$(printf '{"hook_event_name":"SessionStart"}\n' | bash "$hook" --plain .)
    case "$reply" in
        *"$1"*) echo "ok brief $1";;
        *) echo "missing brief $1"; exit 1;;
    esac
}
echo "last_synced_commit: $ahead" > "$tracker"
brief_has 'non-ancestor'
echo "last_synced_commit: $stamp" >> "$tracker"
brief_has 'not a commit hash'
git checkout -q --detach "$stamp"
echo "last_synced_commit: $stamp" > "$tracker"
git commit --allow-empty -qm 'Safe-Code: 5.1.3' -m 'ordinary change'
brief_has 'STALE - 1 commit'
git checkout -q --detach "$stamp"
git commit --allow-empty -qm save -m 'Safe-Code: 5.0'
expect save-only
rm "$tracker"
ln -s ../../old "$tracker"
brief_has 'unsafe'
rm "$tracker"
echo "last_synced_commit: $stamp" > "$tracker"
tree=$(git rev-parse 'HEAD^{tree}')
parent=$(git rev-parse HEAD)
for ((i=1; i<200; i++)); do
    parent=$(git commit-tree "$tree" -p "$parent" -m save -m 'Safe-Code: 5.1.4')
done
git update-ref HEAD "$parent"
expect save-only
git commit --allow-empty -qm save -m 'Safe-Code: 5.1.4'
expect review
brief_has 'over 200 commits'
