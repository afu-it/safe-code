# safe-code reference: --save procedure detail

> Loaded (Layer 3) on `/safe-code --save` only. What you write before you run
> `scripts/save.sh`: shapes, tables, and what goes where. The script does the checks, commits,
> stamps, `SESSION.md` wipe, and Save Bridge; `bash <skill>/scripts/save.sh --help` prints the
> full contract. The Step 8 banner lives in
> `references/final-banner.md`.

## Writing the session files safely

- Never write a file in the same shell expression that reads it (`sort f > f`,
  `cat f | sed … > f` truncate it to nothing before the read). Write a temp file, then `mv` it.
- `save.sh` refuses a note git does not hold when it lost more than half its lines since the
  last save, and names the copy in `.safe-code/backups/` to restore from. Restore it; move the
  copy away only when a task explains the cut.
- A session file already lost before this save (ignored, never committed): print a recovery
  step for the user. The host's own transcript store of earlier sessions may still hold the
  content. Never read outside the project root yourself (Scope Rule).

## What to pass

- `--commit`: one per task, whole files, deleted ones included. Do not re-run verification
  between groups: each task was verified during the run. A task that cannot stand alone goes
  in one commit with its dependency.
- Root scaffold from a first run (`AGENTS.md`, the provider bridge, `.gitignore`,
  `.codegraph/.gitignore` on its first appearance): its own group(s), after the code.
- `.gitignore`: name it when this run edited it. When it lacks the `.last-save` or `backups/`
  line, `save.sh` adds the line and commits it without being told; do not add them by hand.
- `--notes`: every `context/`, module note, spec, and `CHANGELOG.md` file you wrote. The six
  session files and `progress-tracker.md` are always in.
- `--no-commit`: notes are checked and stamped on disk, nothing is committed (team adopt on
  the default branch, `references/adopt.md`).

| Work | type |
|---|---|
| dead-code removal, rename, restructure (Step 7) | `refactor` |
| bug fix (`$debug-issue` / issue tracker) | `fix` |
| new feature from a feature spec | `feat` |
| test additions/changes | `test` |
| `AGENTS.md` and other docs | `docs` |
| config/tooling/`.gitignore` | `chore` |

## Last Session block shapes

You write this into `ACTIVE.md`; `save.sh` fills in `saved_at:`.

```md
## Last Session
status: saved
saved_at: -
completed:
  - <slice>
pending:
  - <slice>
next_action: <what to do on resume>
```

`pending:` carries every unfinished task as written — `[ ]`, `[~]`, `[p] … parked: needs
approval (…)`, `[!] … abandoned: …` — so the next session sees which wait on the user. A
parked removal plan drafted in `SESSION.md ## Drafts` is applied now: its task line to
`pending`, its plan to `BACKLOG.md`.

After all pending done, reset to:

```md
## Last Session
status: completed
saved_at: -
completed: all
pending: []
next_action: none
```

## LOG.md Trim Rule — procedure

Check LOG.md line count on every `/safe-code --save`.

```
if LOG.md > 200 lines:
  -> Collect all entries older than 7 days
  -> Summarize them into one block at the bottom:

  ## Archived Summary [<oldest date> - <7 days ago>]
  - <bullet summary of what happened in that period>

  -> Keep last 7 days of entries as-is above the archive block
  -> Never delete any information — only compress old entries
  -> Append new entries above everything as usual
```

This keeps LOG.md scannable without losing history.

## Session Scope Rule + Session-File Discipline

A save records only what changed or was learned *this session*. Update the project brain
only where session evidence contradicts or extends it — never re-summarize the whole
project into session files or regenerate context wholesale. What earns an entry:

| Event | Goes to |
|---|---|
| Architectural/design decision made | `progress-tracker.md` Architecture Decisions |
| Current focus changes | `ACTIVE.md` Current |
| Task completed + verified | `SESSION.md` `[x]`; typed `LOG.md` entry on save |
| Unrelated/deferred work discovered | `BACKLOG.md` |
| Durable lesson, workaround, audit note | `MEMORY.md` |
| New feature idea | `feature-specs/` as `status: suggested` |
| User states a durable preference | `user-preferences.md` |
| Context fact goes stale or is superseded | pruned from its file -> one `pruned:` line in the save's LOG entry (Brain Budget, `references/agents-md-authoring.md`) |
| Command runs green | `AGENTS.md ## Commands` re-stamped (`verified: <short-sha> · <date>`, tests `known total: N`) |

Do NOT log typos, renames, formatting, intermediate saves, or transient retries; batch related
small changes. Test: "would this be useful in a retrospective or handoff?" When quoting long
output, keep head + tail with `…[elided ~N lines — do not infer content]…` between.

## Draft-Until-Save Sync Table

During work, draft updates in `SESSION.md`. Apply them to persistent docs only on `/safe-code --save`, except scaffold files and active feature specs.

| File | Draft during work | Apply on `/safe-code --save` |
|---|---|---|
| `AGENTS.md` | Missing/stale Read First rules, commands, project facts | Yes |
| `.safe-code/context/project-overview.md` | Evidence-backed product/project facts | Yes |
| `.safe-code/context/architecture.md` | Evidence-backed stack, boundaries, invariants | Yes |
| `.safe-code/context/user-preferences.md` | User-approved preferences, hard dislikes, recurring instructions | Yes |
| `.safe-code/context/modules/<module>.md` | Module notes: new note for a module worked in without one; refresh for every module this run edited, named under `--notes` so `save.sh` re-stamps `synced:` (`references/deep-read.md`, Keeping notes true) | Draft during work; write on save (setup: written immediately) |
| `.safe-code/context/user-preferences.local.md` | Personal `## Git Identity` / `diary_path` (team mode: never the shared file) | Yes — on disk only, gitignored, never committed |
| `.safe-code/context/code-standards.md` | Verified conventions | Yes |
| `.safe-code/context/ai-workflow-rules.md` | Workflow rules discovered from repo/team docs | Yes |
| `.safe-code/context/ui-context.md` | UI tokens/components only when UI work occurs (file created then) | Yes |
| `.safe-code/context/progress-tracker.md` | Current phase, completed work, decisions, safe notes | Yes |
| `.safe-code/context/current-issues.md` | Append/update issue entries on error triggers (local-only, gitignored) | No — written live, never via save |
| `.safe-code/context/feature-specs/*.md` | Active spec before implementation; `status: suggested` spec for new ideas | Write immediately when needed |
| `.safe-code/CHANGELOG.md` | Releasable changes (file created on the first one) | Yes |
| `ACTIVE.md` | Last Session, pending checklist, next_action | Yes |
| `SESSION.md` | Live task list, temp decisions, draft doc updates (`## Drafts`) | Live during work; wiped by `save.sh` |
| `LOG.md` | Safe typed summary only | Yes |
| `MEMORY.md` | Audit/refactor notes not canonical context | Yes (`save.sh` refreshes the date when there is no content) |
| `safe-refactor-code.md` | Flagged candidates and guardrails | Yes (`save.sh` refreshes the date when there is no content) |
| `BACKLOG.md` | Operational follow-ups | Yes (`save.sh` refreshes the date when there is no content) |

---

## Retro categories

Ordered by severity; each finding becomes one `retro: <category> — <one line>` item in `BACKLOG.md`:

| Category | Signal in the run | Where the fix goes |
|---|---|---|
| navigation | a file was hard to find | a Navigation-map pointer in `architecture.md` |
| automated checks | a lint/type/test could have caught this mistake | propose the check |
| coding standards | the reviewer needed a rule that does not exist | a new rule in `code-standards.md` |
| AGENTS.md bloat | steering that belongs in standards or checks | move it out of `AGENTS.md` |
| tool economy | expensive or token-wasteful tool calls | a cheaper command or a recorded shortcut |
| no-ops | steering lines that changed no behaviour | delete them |
| information access | a fact the agent could not reach | record where it lives, or an Open Question |

Principle: the review step enforces standards, because the implementing agent carries all the context pressure. A clean run writes nothing.

## Graveyard entries

- Entry shape (one line in `safe-refactor-code.md ## Graveyard`):
  `- <date> · <path> (<whole file | symbol>) · why: <reason> · evidence: <scan + positive control> · restore: <git revert <hash> | .safe-code/backups/<file>.<stamp>>`
- Write `git revert <hash>` as it stands: `save.sh` fills in the hash of the commit that
  removed the file.
- Untracked or gitignored files (and a local-only brain) have no commit to revert to — the
  `restore:` points at the `.safe-code/backups/` copy taken before the rewrite (`cp -p`).
- Entries are **never deleted**. When the list grows long, compress old entries LOG-trim
  style, keeping path + restore pointer for each.
- A removed shipped feature also flips its spec to `status: removed (<date>)` with the same
  restore pointer; the spec file stays.
