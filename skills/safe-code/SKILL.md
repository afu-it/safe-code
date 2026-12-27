---
name: safe-code
description: "Use whenever the user invokes /safe-code or any wrapper of it (/skill:safe-code, /skills safe-code, $safe-code, @safe-code, or bare safe-code), including --continue to resume saved work and --save to finalize docs and commit. Also use for first-time project setup, or restoring project context or session memory."
version: "5.2.1"
---

# Safe Code

Set up and keep a project brain, and resume saved work. Think before acting, decide independently, and ask only when a decision is irreversible or intent is genuinely unclear. Apply `$senior-dev` discipline throughout.

**The user's own setup wins.** Their current message, their `CLAUDE.md` / `AGENTS.md` / rules files, and a workflow they already run (playbooks, a todo tool, a reply style) outrank this skill's banners, Reasoning blocks, checklists, and approval stops on reversible work. The Safety Invariants always hold.

## Scope Rule (Read This First)

**Everything operates inside the current project root only.**

- Never write outside it; session files never go to a home path (`<project-root>/.safe-code/ACTIVE.md`, never `~/.safe-code/ACTIVE.md`). Outside it, read only skills and instructions the user's setup loads.
- Project root = the nearest directory holding `.safe-code/` (walking up, never above the git toplevel), else the git toplevel (`references/monorepo.md`).
- codegraph's index lives only in `<project-root>/.codegraph/`. Never edit global agent/MCP config yourself.
- **Two user-granted exceptions:** (1) the Save Bridge may *append* to the single absolute `diary_path` in `user-preferences.md` (or `.local.md`) — append-only, existence check only, never read, created, or committed; (2) only after the user's explicit **yes** to the codegraph install question, `codegraph install --target <this agent> --location global --yes` may wire the MCP server into the running agent alone (never `--target all`).

## Safety Invariants (every command, every mode)

- **Never push.** Every save is a local commit only; remote detection never triggers a push.
- **Never copy secrets, raw logs, stack traces, private URLs, or `current-issues.md` content into a committed file.** A sanitized one-line `LOG.md` summary is the committed history.
- **Never overwrite an existing file** when scaffolding, migrating, or writing bridges: create missing files, append clearly-marked blocks, or report the conflict. Never write a file in the shell expression that reads it (`sort f > f` truncates it) — temp file, then move.
- **Gitignore work artifacts at creation, not later** (captures, mirrors, scratch, logs, unpacked bundles) — they routinely hold live tokens.
- **Redact before you show.** Every secret becomes `<REDACTED>` before it reaches the transcript; build debug loops on env vars; quote captured artifacts (HAR, request dumps) only on signal lines. Not enough to diagnose -> say so and ask. A secret that reached the transcript is burned: draft `rotate <name>` into `BACKLOG.md` (name only).
- **Inspect secret-bearing files by shape** (`.env*`, auth/session stores, token caches, keychains): key names, byte length, mtime only (`cut -d= -f1`, `wc -c`, `stat`); never `cat` them or print a value. Before a vendor CLI `login` / `keys add`, check where it stores the credential, prefer env vars, warn and ask — never run it for the user.
- **Shared checkout, no destructive git.** Before any git command that rewrites the working tree or reads an old commit, follow `references/multi-session.md` (Shared-checkout rules). Subagents too.
- **One shell command, one purpose.** Never chain `rm` into unrelated work. Tracked files -> `git rm`; untracked -> `.safe-code/backups/` or the OS trash, never `rm`.
- **A version or setup the user chose is not reverted on a regression.** Fix forward; offer the revert, never take it unasked.
- Deploy CLIs ship the working tree. Record this in AGENTS.md and check live state before rollback. Before DB deployments enforce `references/migration-gate.md`. Safe Code never deploys.

## Six-File Save Rule

Every `/safe-code --save` MUST update all six session files in `.safe-code/` — no "nothing changed" skips:

| File | Always written on save |
|---|---|
| `ACTIVE.md` | Last Session block, pending list, `next_action` |
| `SESSION.md` | Wiped to the carry-forward template (`references/doc-templates.md`, SESSION.md carry-forward), fresh date stamp |
| `LOG.md` | One typed entry, newest at top, with a `plain:` one-line recap a non-coder can read |
| `BACKLOG.md`, `MEMORY.md` | Drafted items applied; otherwise refresh the `_<DATE>_` stamp |
| `safe-refactor-code.md` | Flagged candidates + Graveyard entries (real commit hashes) applied; otherwise refresh the stamp |

A stamp never covers an unfilled template placeholder (fill, delete, or make it an Open Question; templates-by-design exempt). Before reporting done, verify all six in the commit diff; files not committed — local-only brain, team-mode per-developer files, or nothing committed at all (team adopt on the default branch) — are verified by their fresh date stamp on disk.

## Doc Structure

For note health and missing-file recovery, read `references/recovery.md`.

```
<project-root>/
├── AGENTS.md                      <- canonical entry point + Read First order (source of truth)
├── CLAUDE.md                      <- only under Claude Code: thin @AGENTS.md bridge (no state)
└── .safe-code/                    <- the project brain + all session state (continuity)
    ├── ACTIVE.md                  <- saved resume point; written on /safe-code --save
    ├── SESSION.md                 <- working memory + draft doc/context updates
    ├── LOG.md                     <- append-only safe diary; no raw secrets/log dumps
    ├── BACKLOG.md                 <- operational task queue
    ├── MEMORY.md                  <- temporary audit/refactor architecture notes
    ├── safe-refactor-code.md      <- refactor rules and flagged candidates
    ├── CHANGELOG.md               <- release history (created on the first releasable change)
    ├── .last-save                 <- empty save stamp (mtime only; always gitignored)
    ├── backups/                   <- gitignored copies taken before in-place rewrites
    └── context/                   <- project brain; canonical long-term context:
        project-overview.md (what, who, goals) · architecture.md (stack, boundaries,
        invariants, Navigation map) · user-preferences.md · code-standards.md ·
        ai-workflow-rules.md · ui-context.md (created on first UI work) · progress-tracker.md (phase,
        goal, decisions) · current-issues.md (issue tracker; local-only, gitignored) ·
        feature-specs/00-template.md (+ <NN>-<name>.md specs with a status: field) ·
        modules/<module>.md (deep note per module; read on demand)
```

`AGENTS.md` + `.safe-code/` are the single source of truth for every agent: continuity belongs to the project, not the tool. Never store session/context docs in `.codex/`, `.claude/`, `.cursor/`, `.windsurf/`, or `.agents/`; such a folder is legacy **only when it holds safe-code session files** — `.agents/skills/`, real subagents in `.claude/agents/`, and bridge pointers are the user's and never moved.

## Loading Layers

**Layer 1 — Entry (every session):**

```
AGENTS.md — root instructions and Read First order
.safe-code/context/: project-overview.md · architecture.md · user-preferences.md · code-standards.md ·
  ai-workflow-rules.md · ui-context.md (only for UI/design work) · progress-tracker.md (Current
  Phase, Current Goal, Next Up, Open Questions only)
.safe-code/, each only if present: ACTIVE.md (Before/Current/Next blocks only) · SESSION.md
  (Carry Forward + `## Drafts` only) · LOG.md (last 3 typed entries only)
```

Never read `.safe-code/context/current-issues.md` during normal work; read **and append to** it when the user reports an issue (Issue Tracking Rule) or references the file.

The session's **first** reply starts with one banner line: `[safe-code: brain loaded @ <last_synced_commit | unsynced>]`; no context -> `[safe-code: no project brain — run /safe-code]`, or `[safe-code: no project brain — initializing now]` when the invocation already IS `/safe-code`.

**Layer 2 — Resume (`--continue` or auto-continue):** full `progress-tracker.md`, `ACTIVE.md`, `SESSION.md`, and `LOG.md` (when `Last Session.status = saved`); plain `/safe-code` auto-uses it when saved unfinished state exists.

**Layer 3 — Detail (triggered only):** the active feature spec, `architecture.md` for impact checks, `MEMORY.md`, `safe-refactor-code.md`, `BACKLOG.md`, `.safe-code/CHANGELOG.md`, and `references/*.md` — each only when its step or **Layer 3 Trigger** says so. A trigger naming a section means: read that section only.

## Project Context vs Session State

`.safe-code/context/` is the long-term brain: drafted during work, finalized on `--save`, never secrets or raw logs. Session files are runtime memory: `SESSION.md` written during work, the rest on save, summaries only. `user-preferences.md` takes only explicit, durable preferences (clearly stated or repeated), drafted in `SESSION.md`.

**Source-of-Truth Ownership.** Each fact has one canonical home (root rules -> `AGENTS.md`, product -> `project-overview.md`, stack/invariants -> `architecture.md`, conventions -> `code-standards.md`, phase + decisions -> `progress-tracker.md`, feature scope -> `feature-specs/`, resume point -> `ACTIVE.md`, live tasks/drafts -> `SESSION.md`, refactor candidates -> `safe-refactor-code.md`). On disagreement prefer executable repo evidence, then the canonical home, then session notes; record the mismatch in `SESSION.md`, fix the home on `--save`.

> **Layer 3 Trigger:** When unsure where a fact belongs, read `references/source-of-truth.md` (Ownership Table).

**Evidence Tags.** Load-bearing technical claims in context files carry `[extracted: <path|command>]` (a re-verifiable pointer), `[inferred: <basis>]`, or `[user-confirmed: <date>]` (never upgraded by repetition). A technical claim that cannot be tagged `[extracted]` is an Open Question; no negative fact from silence. External API/doc claims keep their quoted line in a feature spec only; context files get a pointer.

> **Layer 3 Trigger:** Before writing a negative claim, a user-confirmed fact, or an external-API claim into a context or spec file, read `references/source-of-truth.md` (Evidence Rules).

**Verify-First Rule (never guess; every run mode).** A claim an edit, a decision, or the user's next step depends on rests on something checked **this session**: the code read, a `codegraph` / `rg` result seen, a command run, or — outside the repo (library or API behaviour, versions, service limits) — the installed source or the official docs. The brain, a filename, and memory of similar projects are leads: they say where to look; the code says what is true. Cannot check -> say `unverified: <claim> — <how to check>`, ask or park (`[p]`); never fill the gap with a plausible value or build on an `unverified:` item.

> **Layer 3 Trigger:** Before relying on a claim about something outside the repo, read `references/verification.md` (Verify-First).

**Read-Before-Touch Rule (every run mode).** Before editing a file, read all of it, the callers of each symbol being changed (`codegraph callers` / `impact`, confirmed with `rg`), the tests that cover it, and its module note (`.safe-code/context/modules/`); record `read: <files> · callers: <n> · tests: <which>` on the task. Before the first check run on changed code, write `predict: <what it will show>`; a different result is a `surprise:` — stop, find the wrong belief, never patch toward green.

> **Layer 3 Trigger:** Before the first code edit of a run, and when writing or refreshing module notes (setup, `--save`), read `references/deep-read.md`; before a `predict:`, `references/verification.md` (Predict, Then Compare).

## Command Recognition (Read Before Parsing Any Command)

`/safe-code`, `/skill:safe-code`, `/skills safe-code`, `/skill safe-code`, `$safe-code`, `@safe-code`, bare `safe-code`, and `run safe-code` are the same invocation. Strip the wrapper and name; map the rest:

- empty -> `/safe-code` (setup without a brain; light resume with one)
- `--continue` | `continue` | `-c` | `resume` -> continue mode (light)
- `--audit` | `audit` | `cleanup` | `hygiene` -> retired: print "`--audit` is gone. Use the `codebase-pruner` skill for dead code, or your own review workflow." and run nothing
- `--save` | `save` | `-s` | `finish` | `end` -> save mode
- `--explain` -> retired: print "`--explain` is gone. Ask in plain words instead, e.g. `explain this project`." and run nothing
- `--codegraph` | `codegraph` | `graph` | `--graphify` | `graphify`, with or without a question -> retired: print "`--codegraph` is gone. Ask the graph with `codegraph explore "<question>"`; the `build-graph` skill builds it." and run nothing
- `fresh pass` | `fresh setup` | `ignore saved state` -> force a fresh pass
- unrecognized -> plain `/safe-code` with the text as the user's request.

**Flag-only shorthand:** with `.safe-code/` present, a bare flag message (`--save`, `--continue`) is that mode; a bare retired flag gets its line above. Bare *words* (`save`, `continue`) are NOT claimed unless context makes the intent clear. Print canonical `/safe-code --<mode>` forms.

## Run Modes (setup, light)

Pick right after legacy migration, before the task list. A project **has a brain** when `AGENTS.md` and a populated `.safe-code/context/` both exist.

| Run mode | When | What runs |
|---|---|---|
| **setup-fresh** | no brain; empty or just-started repo | Step 1 scaffold + code graph when the CLI is installed (Step 3f) + First-Run Population + Context Self-Test |
| **setup-adopt** | no brain; ≥ 20 commits or ≥ 30 tracked source files (vendored/generated excluded) | setup-fresh, plus memory import, bounded history mining, scope cap, branch suggestion, WIP question |
| **light** (default with a brain) | `/safe-code` or `--continue` | Layer 1 (+ Layer 2 when saved), `codegraph sync` when indexed, Context Freshness Check, Steps 3a–3c, Step 3e before a commit, then `next_action` or the user's request |

- A **targeted** ask ("fix this bug", "rename X", "remove this dead module") stays light through the normal steps for that task (`$debug-issue`, `$safe-refactor-code` or `$codebase-pruner` on that scope, `$review-changes`, Smoke-Verify).
- No run starts a dead-code scan, a refactor, or a removal the user did not ask for. Every safety rule still applies; the user's task executes per the Step 3a git state. Record the mode in `SESSION.md` and on the Step 8 `Run:` line.

Setup-adopt is read-only toward the user's files (originals never modified; imports tagged `[extracted: <file>:<line>]`); in team mode nothing is committed on the default branch without the `safe-code/adopt` branch. Banner `Run: setup (adopt) · Coverage: ~N%`.

> **Layer 3 Trigger:** On setup-adopt, read `references/adopt.md` (import rules, history commands, scope cap, branch rule, WIP question). A setup run whose fresh/adopt count is unclear reads its Detect section only.

## Command: `/safe-code`

1. Locate the project root and its single `.safe-code/` folder.
2. Legacy layout present -> Legacy Layout Migration.
3. Pick the run mode (Run Modes).
4. Saved unfinished state -> behave like `--continue` and print: `Saved safe-code session found; resuming automatically. Say "fresh pass" to ignore saved state.`
5. Otherwise run the mode: setup (adopt: import + history first) or light (brain status + Next Up, then the request).

## Command: `/safe-code --continue`

Resume with full context — a light run. Legacy layout -> migrate before loading. Read `AGENTS.md`, Layer 2 in full, the active feature spec when resuming a feature, and `MEMORY.md` / `safe-refactor-code.md` only for refactor/debug resumes.

- **Unsaved work.** `SESSION.md` holds work (an `[~]` item, a done task annotated `files:`, or content under `## Drafts`) -> print `Unsaved work from the last session found in SESSION.md — merged into this run; /safe-code --save keeps it.` and MERGE its tasks and drafts into this run's list. Never overwrite or wipe it; only `--save` does.
- **Probe pending items** before presenting them: one cheap probe per checkable item (`git log`, merge/PR state, the file it creates); close items already done, noting what closed each.
- Saved state contradicting repo evidence -> trust the repo, record the mismatch in `SESSION.md`.

## Command: `/safe-code --save`

```
0. Legacy setup config found -> Legacy Layout Migration first, so the save lands in .safe-code/
1. Review SESSION.md drafts; 2. apply approved context/doc updates (incl. parked plans);
   .safe-code/CHANGELOG.md only for releasable changes (created on the first one)
3. Ensure a local git repo exists when the repo state allows it
4. Atomic commits of this run's paths outside .safe-code/, each with the `Safe-Code: <version>` trailer
   (first save after setup-adopt -> branch rule first, references/adopt.md)
5. Retro -> `retro:` items in BACKLOG.md; nothing found, nothing written
6. Stamp only now, so it covers step 4: progress-tracker.md safe summary; last_synced_commit = HEAD, context_synced_at = today, last_synced_branch = git symbolic-ref --short -q HEAD (use - if detached or unavailable); edited module notes: synced = HEAD
7. Update ALL SIX session files (untracked or local-only -> back up each first): ACTIVE.md ·
   SESSION.md (carry-forward template) · LOG.md (typed entry + `plain:`, then trim) · BACKLOG.md ·
   MEMORY.md · safe-refactor-code.md — then touch .safe-code/.last-save (empty, gitignored)
8. Last commit: the .safe-code/ files (none when the brain is local-only)
9. Save Bridge: `diary_path:` declared and the file exists -> append one block
10. Report commit hashes + types + local-only status + paths left uncommitted (not this run's) + next action
```

LOG.md over 200 lines -> compress entries older than 7 days into one `## Archived Summary` block; never delete information.

> **Layer 3 Trigger:** On `--save` (and only then), read `references/save-procedure.md`: split procedure, commit types, backup + line-count check, Last Session shapes, LOG trim, sync table, Session-File Discipline, Graveyard hashes, Retro categories, Save Bridge steps.

**Atomic Commit Split Rule.** One save = **several atomic commits**: code/behavior tasks first in task order (`type: subject` from each annotation), then `AGENTS.md` and root scaffold (bridges, `.gitignore`) as their own `chore:`/`docs:` group, then ONE final `docs: sync .safe-code session files` commit, never mixed with code. Never `--no-verify`; no re-verification between commits. Every safe-code commit ends with the trailer `Safe-Code: <version>` (`git commit -m "<type: subject>" -m "Safe-Code: <version>"`) — how the Context Freshness Check tells safe-code's commits from drift.

Stage **only paths this run touched** — every `files:` annotation in `SESSION.md` (carried-over tasks included) plus files safe-code wrote — by explicit path; never `git add -A`, `git add .`, or `commit -a`. Unclaimed dirty paths go on the report as `left uncommitted (not this run's)`. Overlapping hunks, a thin task list, or unseparable changes -> ONE commit of this run's paths outside `.safe-code/`, then the docs commit + `LOG.md` note `atomic split skipped: <reason>`. Splitting never fails or blocks the save.

> **Layer 3 Trigger:** Before staging anything while another session may share the checkout, read `references/multi-session.md` (Staging only this run's paths).

**Local-Only Brain.** `git check-ignore -q --no-index .safe-code/` or `git check-ignore -q --no-index .safe-code/context/` succeeds -> the brain is **local-only** (the second form catches `.safe-code/*`; `--no-index` catches an ignored-but-tracked brain). Ignoring only per-developer session files (e.g. `SESSION.md`) is team mode. Still tracked (`git ls-files .safe-code` non-empty) -> print `git rm -r --cached .safe-code` (never run it). `--save` on a local-only brain writes all six files on disk, commits code and scaffold only, and the `Brain:` line adds `local-only (gitignored)`. Whenever `.safe-code/` is untracked or ignored, `--save` backs up each session file to `.safe-code/backups/` and re-counts lines: a file that shrank by more than half with no task explaining it -> stop, restore, report.

**Save Bridge Rule.** `## Save Bridge` with `diary_path: <absolute path>` in `user-preferences.md` (or `.local.md`, which wins) -> after the commits, append **one** dated block (project, `plain:` recap, hashes, `next_action`). Never create (absent -> `Save bridge: skipped (file not found)`), read, or commit it; no secrets or raw output; outside the Six-File rule.

**Draft-Until-Save Rule.** Draft updates to `.safe-code/context/*.md`, `AGENTS.md`, `.safe-code/CHANGELOG.md`, and continuity docs under `SESSION.md ## Drafts`; apply on `--save`. Written immediately: missing scaffold files; the three setup `.gitignore` entries; First-Run Population of empty scaffold files; issue entries in `current-issues.md`; feature specs (incl. `status: suggested`); code the user's task requires.

## Measure Twice, Cut Once Policy

Every run keeps a visible checklist in `SESSION.md ## Task List`. HARD RULE: every file the run leaves behind is one a task claims and a later agent needs.

- Write the checklist before Step 3; update it after every major step. States: `[ ]` todo · `[~]` active · `[x]` done after the action **and** its verification · `[p]` parked · `[!]` abandoned.
- New work becomes a new task, never invisible work; deferred work is drafted for `BACKLOG.md`. Never claim completion unless checklist, verification output, and summary agree; failed verification keeps `[~]`/`[ ]` with a note.
- `[x]` carries `· type: <commit type> · files: <paths>`, recorded while fresh (the save splits and stages by it; missing = single-commit fallback). A run touching nothing outside `.safe-code/` may close with a bare `[x]` (a bridge or `.gitignore` write is not docs-only).
- Every meaningful task carries its closing check **before** work starts: `check: <command> · expect: <success-only token>` (exit 0 **and** the token), or `check: manual · evidence: <artifact, path, line, or measurement>`. A description of work is not evidence; ambiguous evidence keeps `[~]`. A new test counts only after it was seen failing without the fix.
- **Park, don't stall.** Work waiting on an approval this session cannot get (a removal plan in a non-interactive run, a user decision) is `- [p] <task> · parked: needs approval (<what>, <who decides>)` — open, not abandoned; the banner counts it separately.
- **Abandon, never drop.** An impossible task stays as `- [!] <task> · abandoned: <reason + who must decide>`; a run with one is never complete or clean.
- `--save` copies every unfinished item (`[ ]`, `[~]`, `[p]`, `[!]`) into `ACTIVE.md Last Session.pending` and sets `next_action`.

> **Layer 3 Trigger:** Before writing check annotations, or closing a task on test, scan, or smoke evidence, read `references/verification.md` (Task Checks, Test Runs).

**Decisions and output size** follow `$senior-dev`. Binding minimum: irreversible or Low confidence -> stop and show options; reversible + High confidence + technical + discoverable -> act and log the reasoning, a change over 10 files in verified slices; Medium candidates are flagged; deleting one needs explicit approval. Step 3 emits one Reasoning block shape — full only when risky, non-default, or surprising, else `Reasoning: <decision> — <why> (reversible: yes)`. Ceremony compresses output, never verification.

> **Layer 3 Trigger:** Before emitting a full Reasoning block, or when unsure how much to print, read `$senior-dev` (Decision Framework, Reasoning Format, Proportional Ceremony).

**Light checklist** (light runs), then **Default checklist** (setup runs):

```md
## Task List
- [ ] Locate project root; migrate legacy layout if any
- [ ] Load Layer 1 (+ Layer 2 when saved state) and check context freshness
- [ ] Check git state, rollback safety, and other sessions in this checkout
- [ ] <one task per pending item or requested outcome>
- [ ] Review changes + smoke-verify when code changed
- [ ] Identity + account guard (Step 3e, before the first commit)
- [ ] Draft docs/context updates in SESSION.md
- [ ] Save final docs/context updates on /safe-code --save
```

```md
## Task List
- [ ] Locate project root and `.safe-code/` folder; detect saved state or legacy layout migration need
- [ ] Initialize or reconcile AGENTS.md, context, and session docs
- [ ] Load required context for this command; check context freshness (drift vs last_synced_commit)
- [ ] Check git state, rollback safety, and other sessions in this checkout
- [ ] Identity + account guard (Step 3e, before the first commit)
- [ ] Build (setup) or sync the code graph
- [ ] Explore repo facts before context backfill; run context self-test after backfill
- [ ] Draft or update active feature spec if needed; execute scoped code changes if requested
- [ ] Review changes and test coverage; debug verification failures, if any
- [ ] Draft docs/context updates in SESSION.md
- [ ] Save final docs/context updates on /safe-code --save
```

## Step 0: Locate Project Root

Session state lives in `<project-root>/.safe-code/`, shared by every host. HARD RULE: never create a per-tool folder **for session state** (Doc Structure).

## Step 1: Initialize Doc Structure

Create only the scaffold needed for safe operation before reading the codebase; never populate context with guesses. Create every missing path in the Doc Structure tree, plus the running host's bridge when it needs one. Lazy, never created at setup: `ui-context.md` (first UI work) and `.safe-code/CHANGELOG.md` (first releasable change, with a real entry).

- Missing files get templates only; facts come from repo evidence. Add `/.safe-code/context/current-issues.md`, `/.safe-code/backups/`, and `/.safe-code/.last-save` to `.gitignore` if absent.
- **First run** (empty scaffold): populate evidence-derivable files immediately (First-Run Population); later runs draft in `SESSION.md`.
- **Existing Project Backfill.** The repo is the source of truth: backfill context from evidence only, unverifiable facts to Open Questions, specs only for upcoming work, active bugs, refactors, or missing docs (new ideas `status: suggested`); never fake historical specs.

**Team mode.** A git project whose brain is not local-only, with more than one person in the last 90 days (people, not addresses — rule in `references/team-mode.md`, computed by `scripts/check.sh`) or `team: on|off` in `user-preferences.md` -> banner `Team: on (N authors, 90d)`. All six files are still written every save; only what is committed changes. Personal values (`## Git Identity`, `diary_path`) go in the gitignored `.safe-code/context/user-preferences.local.md`, which overrides `user-preferences.md`.

> **Layer 3 Trigger:** When team mode is on, differs from the `.gitignore` state, or `user-preferences.md` sets `team:`, read `references/team-mode.md`.

> **Layer 3 Trigger:** When the repo has more than one package root (workspaces in `package.json` / `pnpm-workspace.yaml`, `go.work`, Cargo `[workspace]`, several manifest dirs), or `/safe-code` runs from a subfolder, read `references/monorepo.md`.

### First-Run Population

So any agent can read real context afterwards and not hallucinate, the **first** run writes evidence-derivable context immediately while each target is an empty scaffold: `AGENTS.md`, `project-overview.md`, `architecture.md` (incl. the Navigation map), `code-standards.md`, `progress-tracker.md` (Current Phase + Open Questions). `user-preferences.md` and `current-issues.md` stay template; a file with real content reverts to Draft-Until-Save. Never invent facts. Dirty paths no task explains are read as committed (`git show HEAD:<path>`) or tagged `[inferred: uncommitted foreign change]`.

**No placeholder survives a `--save`**: an unfilled scaffold section (`<!-- Example -->`, `<TBD>`) in `AGENTS.md` or a context file is populated, deleted, or made an Open Question. Exempt (templates by design): `user-preferences.md`, `ui-context.md`, `current-issues.md`, `feature-specs/00-template.md`, and `ai-workflow-rules.md` while the repo shows no workflow. Then run the **Context Self-Test**.

> **Layer 3 Trigger:** On a first run (or whenever the Context Self-Test triggers), read `references/first-run.md`.

**Provider Bridge.** `AGENTS.md` is always written and is the only required root output. A bridge — a pointer, never state — is written only for the running host and only when it does not read `AGENTS.md` (Claude Code: `CLAUDE.md` with the `@AGENTS.md` import; Gemini CLI: a printed settings snippet, never a file; other hosts: none). Bridges are scaffold files, appended as a `<!-- safe-code:bridge -->` block to an existing host file, never overwritten; older bridges stay untouched.

> **Layer 3 Trigger:** Before writing or reporting a bridge, read `references/doc-templates.md` (Provider Bridge Files).

**Session Hook Offer (opt-in, Claude Code only).** In a git project with neither a safe-code reminder hook in `.claude/settings.local.json` nor a recorded decline -> offer the `SessionStart` hook that runs `scripts/save-reminder.sh` (brain brief + unsaved-work reminder; never commits, saves, or blocks). Never re-offer after a decline. **Non-interactive run** -> no offer, nothing recorded. An older safe-code entry under `Stop` -> report it and offer the replacement.

> **Layer 3 Trigger:** Only when the offer (or the `Stop` replacement) can actually be answered — an interactive session — read `references/save-reminder-hook.md`.

**Legacy Layout Migration.** Pre-v3 per-tool `agents/`+`memory/` folders and the v3 `.agents/` + root `context/` + root `CHANGELOG.md` are legacy only with a safe-code marker (Doc Structure). Detect on **every** command and migrate immediately: move only safe-code's files into `.safe-code/` (`git mv` when tracked), patch old config paths, remove emptied legacy folders, log ONE `decision` entry. Never overwrite a destination (report the conflict); never remove a folder still holding foreign files.

> **Layer 3 Trigger:** When any legacy layout is detected, read `references/legacy-migration.md`.

**Doc + Session Templates.** Fallback shapes apply to missing files only; `references/agents-md-authoring.md` is the canonical home of `AGENTS.md` authoring (helpers defer to it).

> **Layer 3 Trigger:** When creating or reconciling scaffold files, read the sections of `references/doc-templates.md` for the files that are missing (its section guide says which), and `references/agents-md-authoring.md` (its section guide likewise) when writing `AGENTS.md`. `references/examples.md` only when unsure what a good run looks like.

**1c. Confirm Initialization.** Print a compact init report: project root, then each scaffold path as created | exists | populated | migrated, the host's bridge (or `not needed`; undetectable host -> `AGENTS.md` only + a line naming Claude Code and Gemini CLI), and the legacy outcome.

## Step 2: Load Context + Detect Session Mode

**2a. Load Layer 1** — the set and slices in Loading Layers (single source).

**2b. Detect saved session from ACTIVE.md** (`/safe-code`, `--continue`). `## Last Session` carries `status: saved|completed|none`, `saved_at`, `completed`, `pending`, `next_action`.

```
status = "saved" and pending/next_action exists -> auto-continue, even for plain /safe-code:
  load Layer 2; print the resume line (Command: `/safe-code`, step 4)
  probe pending items, print "Pending: <pending> | Next: <next_action>", skip completed slices, resume from next_action
status = "completed"        -> Layer 1 only; report status, do the user's request
status = "none" or no block -> Layer 1 only; start setup/orientation
```

Fresh-pass phrases -> no auto-continue; record it in `SESSION.md`.

**2c. Create or Update Task List** before Step 3, from the run mode's checklist (Light or Default above). Fresh run -> that list. Auto-continue or `--continue` -> merge in `ACTIVE.md Last Session.pending` **and** any work `SESSION.md` still holds from an unsaved session (`--continue`) — never overwrite it. `--save` -> unfinished items to `ACTIVE.md pending`, `next_action` = first unfinished task.

**Request inventory.** When the user asked for anything beyond the bare command, list each independently omittable outcome and acceptance-changing constraint as a numbered row in `SESSION.md ## Requested`, mapped to the task that observes it. At Step 8 an unmapped or unobserved row blocks the completion claim.

## Context Checkpoint Rule

A checkpoint = update `SESSION.md` now (task states, drafts, current slice) so auto-resume works even if the session dies. Checkpoint when a phase or verified slice completes, when scope grows unexpectedly, and on context pressure (then suggest `--save` + `--continue` in a fresh session). **Stall rule.** Progress is a task changing state, a check flipping, or a new fact — not editing notes, re-reading, or re-running a green check. Three cycles without state change on the active task -> checkpoint, write the blocker into `ACTIVE.md next_action`, and route to `$debug-issue`, park for the user (`[p]`), or abandon (`[!]`).

## Context Freshness Check

`--save` writes `last_synced_commit` and `context_synced_at` to `progress-tracker.md`. On `/safe-code` and `--continue`, run the bundled `scripts/check.sh`. Verify working files separately.

- Missing stamp? Populate empty files and review existing ones.
- Accept HEAD or an ancestor followed by at most 200 commits, each with a versioned Safe-Code trailer.
- Otherwise check signal files across the verified range or inspect current files if history is uncertain. Draft corrections until save. Preserve rationales, lessons, BACKLOG and Open Questions.

> **Layer 3 Trigger:** On drift (stamp != `HEAD`), read `references/source-of-truth.md` (Context Freshness Procedure).

## Context Self-Test

A closed-book exam: can the brain answer a Day-1 agent's questions? Run after First-Run Population and after a large drift refresh; skip on routine resumes. A fresh-context subagent (none -> inline, strictly from loaded context) gets **only** `.safe-code/context/*.md` plus `AGENTS.md ## Commands` and cites file + section per answer — no citation -> **fail**. Gaps are work: discoverable -> write the fact (draft-until-save); unprovable -> Open Questions. Record the result line in `progress-tracker.md` and the summary.

> **Layer 3 Trigger:** Before running the self-test, read `references/first-run.md` (Context Self-Test).

## Issue Tracking Rule

The user reports a problem — any language ("fix this", "failed", "got error", "bug", "not working") or a pasted stack trace — -> record it in `.safe-code/context/current-issues.md` (**local-only, gitignored**): append under `## Open` (title, symptom, error excerpt, repro, notes), fix through the normal flow (`$debug-issue` when needed), then move it to `## Resolved` with `fixed (<date>)` + root cause + one-line fix. Raw content never reaches a committed file — a **sanitized** one-line `bugfix` entry in `LOG.md` is the trail. Never store live credentials there.

## Feature Suggestion Rule

Every proposed feature or enhancement — committed to or not — becomes `.safe-code/context/feature-specs/<NN>-<name>.md` from `00-template.md` with `status: suggested` and `created: <date>` (incremental, `00` reserved, one build unit per file). No building before approval. Lifecycle `suggested -> approved -> in-progress -> done | rejected` (+ `removed (<date>)`); `rejected`/`removed` specs are kept, never re-suggested; no approval while a `[NEEDS CLARIFICATION]` marker remains. Before writing: **redundancy** check and **rejection dedup by concept, not keyword**. Specs describe contracts and **what**, not paths or how.

> **Layer 3 Trigger:** Before writing or flipping a spec, read `references/feature-specs.md`.

## Step 3: Git + Remote Check

**3a. Check git repo state.**

```
if git repo exists AND has commits -> rollback available -> auto-execute after plan
if git repo exists BUT no commits  -> warn user, plan only before executing
if no git repo                     -> require explicit user approval before executing
if worktree dirty -> note it, do not overwrite user changes; clean -> safe to proceed
```

Files safe-code created this run do not make the worktree dirty. Every run checks for **other sessions in this checkout** (other agent processes, extra worktrees, dirty files no task explains, commits after `run_start: <sha>` — record `HEAD` in `SESSION.md` now — that this run did not make): found -> report them, treat their paths as foreign (never staged or reverted), suggest a separate worktree.

> **Layer 3 Trigger:** When another session may share this checkout, read `references/multi-session.md` (Detect other sessions).

**Setup runs — report-only repo checks** (all High; report, never fix, never `git add`): fresh-clone completeness, out-of-band schema migrations, colliding sequential IDs.

> **Layer 3 Trigger:** Before running the report-only repo checks, read `references/audit-checks.md` (Report-only repo checks).

**3b. Remote platform** from the `git remote -v` URL, information only — the save is always **local commit only**: **Bucket A** git-native host; **Bucket B** auto-deploy ("Remote push may trigger deploy, so /safe-code --save never pushes."); **Bucket C** none ("No remote detected."). Never ask. **3c. Reasoning output:** git state, remote, bucket, rollback available, identity (`deferred` until the first commit), other sessions, decision (proceed | require approval), why.

> **Layer 3 Trigger:** When a remote URL does not clearly fit a bucket, read `references/audit-checks.md` (Remote buckets).

## Step 3e: Identity + Account Guard

Once per session, before the first commit or any output that mentions pushing: compare `git config user.name/email` with `## Git Identity` (`user-preferences.local.md` wins); mismatch -> stop before committing, print the project-local fix. No block -> check the leak shapes and draft a `## Git Identity` entry only when one is flagged. On github.com with `gh`, report an active account that is not the remote owner. Inform only — never edit global config, switch accounts, or push. Record `identity: ok | fixed by user | pending`.

> **Layer 3 Trigger:** Only right before the run's first commit (normally inside `--save`), read `references/git-identity.md`. A run that commits nothing never loads it.

## Step 3f: Graph Readiness Check

**codegraph** (external CLI, MIT) is an **optional accelerator**: it never overrides safety, is never a hard dependency or a silent install, and every path degrades to "unavailable, continue without".

- **Index present** (`.codegraph/`) -> `codegraph sync` at the start of every run; failure -> `Graph: stale (sync failed)`, never blocks. MCP wired -> the graph also syncs itself on file changes.
- **No index, CLI installed** -> **setup runs build it** (`codegraph init -y`, before First-Run Population, so the brain is written from the graph and the files), as do refactors and removals with graph evidence in scope (an installed CLI is the consent; it writes only `.codegraph/`); a light run with no graph evidence in scope does not.
- **CLI missing** -> on a setup run, or when graph evidence is in scope, ask the install question ONCE (supply-chain decision; answer recorded in `user-preferences.md`), then follow the reference; decline or non-interactive -> print the commands, run none. Otherwise `Graph: unavailable`.
- Unavailable, empty, or failed -> manual scans; partial -> graph findings for covered languages only. `.codegraph/` ignores itself; `--save` stages only `.codegraph/.gitignore`.

**3f. Reasoning output:** graph status, files/nodes/edges, languages, decision (graph + manual | manual only), why.

> **Layer 3 Trigger:** Only when graph evidence is in scope (setup, refactor, or removal), read `references/graph-integration.md`. A plain `codegraph sync` needs no reference.

## Step 3g: Auto Helper Routing

`/safe-code` decides which helpers run. `$name` means `../<name>/SKILL.md` beside this skill's folder: read that file when the host does not offer the helper as a skill. A workflow the user already runs for the same job (review, debugging, refactoring) replaces the helper.

| Condition | Auto action |
|---|---|
| Any `/safe-code`, `--continue`, or `--save` run | Apply `$senior-dev` discipline |
| First run, missing/thin `AGENTS.md`, or architecture facts needed | `$explore-codebase` or equivalent graph/manual orientation |
| Index exists and is stale, or the branch changed | Sync via `$build-graph`; no index -> Step 3f decides |
| A dead-code scan or a removal the user asked for | `$codebase-pruner` in `Audit` mode first, then Step 7 (Removals) |
| A refactor, rename, or restructure the user asked for | `$safe-refactor-code` |
| **Code** edits (any file outside `.safe-code/` and bridges) or non-trivial risk | `$review-changes` before the final summary |
| A test or verification fails, or the user asks about a bug/regression | `$debug-issue` |
| Code at a trust boundary (input, queries, paths, auth, secrets, outbound requests, dependencies, LLM/tool input) | `references/security.md`: Part 1 before the edit, `$review-changes` Security axis after |
| A security audit / pen-test ask | `references/security.md` (Part 3) |

Helpers never make broad changes because `/safe-code` ran: findings feed `SESSION.md` drafts first; a helper that cannot run -> its fallback inline, noted in the summary. With subagent support, dispatch **read-only** helpers as subagents (writers run inline); a missing, empty, or off-topic summary is a failed dispatch, never "no findings". Outcomes never depend on subagent support.

> **Layer 3 Trigger:** Before dispatching a helper as a subagent, read `references/audit-checks.md` (Helper Execution Mode).

## Step 7: Refactor, Removals, Draft Docs

`$safe-refactor-code` only for a refactor the user asked for. codegraph ready: `callers` + `impact <symbol>` before a rename or shared-code edit (confirm with `rg` after); `sync` + `affected <changed files>` after each slice, to pick tests (it over-reports — the safe side). Then `$review-changes` when code changed or impact is Medium/High; skip only for pure docs/session updates.

**Slices.** One at a time: verify each before the next, roll back only a failing one. A slice closes when a full re-read finds nothing new; slices are **vertical tracer bullets**, a wide mechanical refactor goes expand -> migrate -> contract: `references/verification.md` (Slice Standard).

**Removals.** `$codebase-pruner`, only for what the user asked to remove, never on a setup run.

- Load `safe-refactor-code.md`, then **print the plan first:** `Slice N: <path/to/file>:<symbol>` with `action: delete` and `verify: <command> -> expect: <zero results | tests pass>`. No verification command -> flag it, skip.
- A candidate that is not High, a slice whose own paths are dirty, or a missing rollback (Step 3a) needs explicit approval. Unobtainable this session -> **park** it (`[p]`), the plan drafted in `SESSION.md ## Drafts`.
- **A zero-hit reference scan counts only if it provably ran** (quoted globs, checked exit status, a positive control recorded in the Graveyard `evidence:` field): `references/verification.md` (Scan Proof).

**Graveyard Rule (every removal leaves a way back).** Every executed deletion drafts a Graveyard entry in `SESSION.md`, applied to `safe-refactor-code.md ## Graveyard` on `--save` (hash filled then): `- <date> · <path> (<whole file | symbol>) · why: <reason> · evidence: <scan + positive control> · restore: <git revert <hash> | .safe-code/backups/<file>.<stamp>>`. Untracked or gitignored files have no commit to revert: `cp -p` them to `.safe-code/backups/<file>.<YYYYMMDD-HHMM>` before rewriting and point `restore:` there. Entries are **never deleted**. A removed shipped feature also flips its spec to `status: removed (<date>)` with the same pointer.

**Smoke-Verify After Changes.** Code changed (any run mode) -> before the summary, run the **documented** command from `AGENTS.md ## Commands` (the single source; never invent one; none -> `smoke-verify: no command available`). Pass -> `smoke-verify: passed (<command>) · covers: <what it exercised>`, with the test count matching the `known total`. Timed out, inconclusive, or a pipe that hid the exit status is **never passed**. Record the environment (cwd, runtime/shell, exit status). `[~]` -> `[x]` only on an **observed effect**, never on exit 0 or a tool's "success".

> **Layer 3 Trigger:** Before running Smoke-Verify, read `references/verification.md` (Smoke-Verify, Test Runs, Exit Status).

Verification fails or a regression appears -> `$debug-issue` on the symptom before asking the user. A fresh worktree with red tests -> check the gitignored env files `AGENTS.md` lists first.

## Step 8: Final Summary

Re-read the user's original request and re-measure every count at report time (removed, flagged, tasks, self-test score) — never carry a number from mid-run notes; a disagreement with the task list holds the banner until reconciled. Self-diff the run (`git status --porcelain` + untracked edits vs the task list): a changed file no task claims goes on `Out-of-scope touches:`, and `rg -n '\[DEBUG-' .` must be empty. Changes this run did not make are `foreign` — **never reverted**, never staged; ask only if one blocks a task.

`complete` is earned: any `[!]`, `[p]`, `[ ]`, or `[~]` task (except the `Save final docs/context updates…` item, and `Identity + account guard` on a run with no commit) makes the header `=== safe-code v5.2.1 session ended · <n> abandoned · <n> parked · <n> open ===`. **Plain summary first:** above the banner, a few jargon-free sentences in the user's language — what happened, what it means, what needs them, one next step; bad news first.

```
=== safe-code v5.2.1 session complete ===
Run: <setup (fresh) | setup (adopt) · Coverage: ~N% | light>
Git: <state> | Remote: <URL | none> [Bucket <A|B|C>] | Save: local commit only; no push | Commits: <pending — run /safe-code --save | …>
Brain: <N> lines (budget 300) [· local-only (gitignored)] [· Team: on (N authors, 90d)]
Task list: <done>/<total> · Parked: <none | n> · Abandoned: <none | …> · Requested: <n/n | none declared> · Unverified: <none | n> · Surprises: <none | n> · Out-of-scope touches: <none | …>
Run /safe-code --save to commit and close this session.
```

> **Layer 3 Trigger:** Before printing the banner, read `references/final-banner.md` (full line set, vocabulary) and `references/plain-talk.md` (the plain summary).
