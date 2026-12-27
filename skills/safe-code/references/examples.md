# safe-code reference: worked examples

> Loaded on demand. These are concrete, end-to-end illustrations of what a good
> `/safe-code` run looks like. Use them to match the *shape* of a run — the
> reasoning blocks, the task-list discipline, and the draft-until-save rule. They
> are examples, not templates to copy verbatim.

Each example shows the kind of output and file state a correct run produces. Real
runs vary with the repo, but the discipline shown here should not.

---

## Example 1 — Fresh setup (new or empty repo)

**Situation:** new repo, no commits, thin or missing `AGENTS.md`, no `.safe-code/`.

**Correct behavior:** scaffold docs, write only evidence-backed facts, touch no code.

```
Reasoning:
  Git state: 0 commits, untracked-heavy
  Remote: none (Bucket C)
  Rollback: no
  Decision: plan only; no code changes
  Why: nothing to roll back to; establish the project brain first
```

What the run does:

- Creates `AGENTS.md` and the single `.safe-code/` folder: six session files,
  `context/*.md`, and `context/feature-specs/` inside it (`CHANGELOG.md` and
  `ui-context.md` wait for the first releasable change / first UI work).
- Adds `/.safe-code/context/current-issues.md`, `/.safe-code/backups/`, and
  `/.safe-code/.last-save` to `.gitignore`.
- Reads README, manifests, configs — First-Run Population: writes evidence-derivable
  facts straight into `AGENTS.md` + the empty context scaffolds (`project-overview`,
  `architecture` + Navigation map, `code-standards`, `progress-tracker`), and drafts
  everything else in `SESSION.md`.
- Puts anything unverifiable into `progress-tracker.md` Open Questions.
- Removes/refactors nothing.

Good `SESSION.md` task list at this point:

```md
## Task List
- [x] Locate project root and .safe-code/ folder
- [x] Initialize AGENTS.md, context, and session docs
- [~] Explore repo facts before context backfill
- [ ] Draft docs/context updates in SESSION.md
- [ ] Save final docs/context updates on /safe-code --save
```

Note: setup tasks are `[x]` only after they actually completed; the active task
is `[~]`; nothing is marked done speculatively.

---

## Example 2 — `/safe-code --save` (finalize + local commit)

**Situation:** work is done for the session; time to persist and close.

What `--save` does, in order:

```
0. Legacy setup config found -> run Legacy Layout Migration first
1. Review SESSION.md drafts (## Drafts)
2. Apply approved updates to .safe-code/context/*.md and AGENTS.md
3. Update .safe-code/CHANGELOG.md ONLY for releasable changes
   (created on the first one); ensure a local git repo exists when
   allowed by current repo state
4. Split the session into atomic LOCAL commits (Atomic Commit Split Rule),
   staging only paths this run touched, each ending with the
   `Safe-Code: <version>` trailer: code/behavior tasks first, then
   AGENTS.md + root scaffold as their own chore:/docs: group — degrade to
   a single commit of these paths if the changes cannot be cleanly
   separated
5. Retro -> `retro:` items in BACKLOG.md (nothing found, nothing written)
6. Only now stamp progress-tracker.md: safe summary; last_synced_commit =
   HEAD, last_synced_branch = current branch (use - if detached or
   unavailable), context_synced_at = today
7. Update ALL SIX session files in .safe-code/ (Six-File Save Rule) —
   untracked or local-only brain -> back up each first:
   ACTIVE.md, SESSION.md (wiped), LOG.md (entry + plain: recap),
   BACKLOG.md, MEMORY.md, safe-refactor-code.md
   — files with no new content get a fresh date stamp;
   then touch .safe-code/.last-save (gitignored save stamp)
8. ONE final `docs:` commit for the .safe-code/ files (none when the brain
   is local-only); verify all six session files are in its diff
   (local-only brain: fresh stamp on disk)
9. Save Bridge: diary_path declared and the file exists -> append one block
10. Report commit hashes + types + local-only status + paths left
    uncommitted (not this run's) + next action
```

Sample close-out:

```
=== safe-code v5.2.1 session complete ===
Run: light
Save: local commits only; no push
Brain: 214 lines (budget 300)
Commits: 2 atomic — refactor: remove dead legacyDate + old-uploader · docs: sync .safe-code session files
Removed: src/utils/format.ts:legacyDate, src/legacy/old-uploader.ts
Task list: 12/12 complete; unfinished: none
Next /safe-code --continue: resume from "wire new uploader into routes"
```

The two rules that always hold:

- **Nothing is pushed.** `--save` commits locally only, even when a remote exists.
- **`current-issues.md` is never committed.** The agent writes it only to append or
  update issue entries on an error trigger (Issue Tracking Rule) — and never copies
  its raw content into any committed file.

What the resume looks like next session:

```
you> /safe-code
it > Saved safe-code session found; resuming automatically.
     Pending: wire new uploader into routes | Next: that task
```

---

## Example 3 — Light resume (`/safe-code` on a project with a brain)

**Situation:** the brain exists, the last save left `status: saved` with one pending item, and
the user types `/safe-code`.

**Correct behavior:** a **light run** — resume and do the work; no dead-code scan, refactor,
or removal nobody asked for.

What the run does:

- Loads Layer 1, then Layer 2 (saved state), runs `codegraph sync` only if `.codegraph/`
  exists, and the Context Freshness Check (stamp vs `HEAD`).
- Probes the pending item (`git log` for its commit) — still open, so it stays.
- Writes the **Light checklist** into `SESSION.md`, then works `next_action`.
- Smoke-verifies with the `AGENTS.md ## Commands` test line and compares the count with its
  `known total`.

```
=== safe-code v5.2.1 session complete ===
Run: light
Git: repo found | Remote: <URL> [Bucket A] | Save: local commit only; no push | Commits: pending — run /safe-code --save
Brain: 214 lines (budget 300)
Task list: 6/7 · Parked: none · Abandoned: none · Requested: 1/1 · Out-of-scope touches: none
Run /safe-code --save to commit and close this session.
```

The discipline: a light run skips setup, never the safety rules — git state, other
sessions, the identity guard before a commit, and verification of the user's work all run.

---

## Anti-patterns (do NOT do these)

- Marking a task `[x]` before its verification ran. Done means *verified*.
- Deleting a MEDIUM candidate (dynamic-dispatch/reflection risk) without explicit approval.
- Deleting code with no rollback path (no git, or dirty tree) without approval.
- Writing real content into `.safe-code/context/*.md` mid-session instead of
  drafting in `SESSION.md` and applying on `--save` (exception: First-Run
  Population seeding empty scaffolds).
- Creating `.codex/`, `.claude/`, `.cursor/`, `.windsurf/`, or `.agents/` session-state
  folders — continuity lives in `.safe-code/` only (a provider-bridge pointer such as
  `CLAUDE.md` is a redirect, not state).
- Saving without touching all six session files — an untouched file means an
  incomplete save.
- Pushing to a remote. safe-code never pushes.
- Staging with `git add -A` / `git add .` at save time — another session's dirty files
  end up in your commit. Stage only the paths this run touched.
- Reverting or stashing a change you cannot explain. Label it `foreign`, leave it, and
  ask only if it blocks a task.
- Copying secrets, raw logs, or `current-issues.md` content into persistent docs.
