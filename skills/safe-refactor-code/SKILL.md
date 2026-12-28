---
name: safe-refactor-code
description: "Refactor code safely in small verified slices while keeping repo continuity docs in sync. Uses the codegraph index for callers, impact radius, and affected tests when available. Use when an agent is asked to refactor, restructure, clean up, remove or replace code, modernize modules, or do follow-up hygiene in a repo."
metadata:
  version: "4.1"
---

# Safe Refactor Code

Refactor code in small verified slices, then update the repo's continuity files so future agents can resume without rereading the whole session.

## Core Rules

- Treat `AGENTS.md` at repo root as the main long-term repo memory. Preserve existing content and update it carefully instead of rewriting blindly.
- Keep agent-local `MEMORY.md` short. It is a working summary for the repo, not a replacement for any shared or tool-managed memory system.
- Keep `safe-refactor-code.md` focused on the repo's refactor rules, guardrails, and recurring cleanup workflow.
- `.safe-code/CHANGELOG.md`: under safe-code, only releasable changes, in safe-code's Keep-a-Changelog template (`## [Unreleased]` + typed subsections; the file is created on the first releasable change). Standalone, use today's dated section (`## [YYYY-MM-DD]`, below).
- Prefer additive or scoped edits to docs. Do not wipe user-written history unless the user explicitly asks.
- After refactors, scan for obvious dead code, unused imports, stale helpers, and outdated doc references before finishing.
- Use the codegraph index when available. Fall back to direct source search and verification when it is unavailable or empty.

## Graph-Aware Refactor Rules

- Start graph-assisted refactors with `codegraph explore "<refactor goal>"` (or `codegraph_explore`).
- Run `codegraph sync` before broad refactors (`$build-graph` when no index exists).
- Symbol renames have no graph preview: list `codegraph callers <old>` and `codegraph impact <old>` first, edit, then confirm with `rg "<old>"` -> 0 hits (plus a positive control on the new name).
- For broad or shared-code changes, run `codegraph impact <symbol>` before editing.
- For dead code exposed by the refactor, `codegraph callers <symbol>` empty is a candidate only (it resolves by name); delete only High-confidence candidates after `rg`, config, and dynamic-reference checks.
- Before final summary, run `codegraph sync` + `codegraph affected <changed files>` and run the tests it lists.

## Agent Compatibility

- Write this skill so any AI agent can follow it, not only one product or runtime.
- Prefer generic terms such as "agent", "current repo", and "available verification tools".
- If the host environment has its own global or shared memory system, treat that as separate from repo-local docs.
- If the current repo uses different handoff files, adapt carefully but preserve the same responsibilities.

## Step 0: Locate Doc Folder

Session and continuity docs live in a single agent-agnostic folder at the repo root:

```
doc folder = <repo-root>/.safe-code/
```

No agent detection is needed. Codex, Claude, Cursor, and Windsurf all share the same `.safe-code/` folder so continuity belongs to the repo, not the tool. When the folder does not exist, do not create it: put the notes in your report instead.

Doc file locations:

| File | Path |
|---|---|
| `AGENTS.md` | repo root (always) |
| `MEMORY.md` | `.safe-code/MEMORY.md` |
| `CHANGELOG.md` | `.safe-code/CHANGELOG.md` |
| `safe-refactor-code.md` | `.safe-code/safe-refactor-code.md` |

## Step 0.5: Read AGENTS.md

Read `AGENTS.md` before touching code. Change it only when the refactor makes a line in it wrong or adds a trap the next agent would walk into, and change only that part. Preserve generated blocks (`<!-- BEGIN:xxx -->`).

Missing or empty -> do not write one as part of a refactor; say so, and point at `/safe-code`, which sets it up. Authoring rules: the safe-code skill's `references/agents-md-authoring.md`. Under `/safe-code`, updates follow Draft-Until-Save.

## Workflow

### 1. Read Continuity Files First

Inspect these files when present:

- `.safe-code/safe-refactor-code.md`
- `.safe-code/MEMORY.md`
- `.safe-code/CHANGELOG.md`

If one is missing, create it only if the refactor work makes it useful.

A missing `AGENTS.md` with an equivalent at root (`CLAUDE.md`, `GEMINI.md`, another handoff guide): treat that file as the main continuity document for this run.

### 2. Plan With Graph Context When Available

Use this order:

1. `codegraph explore "<refactor goal>"`
2. `codegraph sync` if the index is stale (`$build-graph` if none exists)
3. `codegraph impact <symbol>` for files or symbols likely to affect callers
4. `codegraph callers|callees <symbol>` for changes that can affect runtime paths

If codegraph fails, record the failure briefly and continue with `rg`, imports, manifests, tests, and direct source reads.

### 3. Refactor in Safe Slices

- Prefer one subsystem or concern at a time.
- Preserve behavior unless the user asked for a behavior change.
- Verify each slice with the narrowest useful checks available: lint, type-check, tests, build, or targeted probe.
- If a refactor exposes dead code, remove obvious leftovers in the same area when confidence is high.
- If cleanup risk is non-trivial or the repo has many stale modules, map blast radius before deleting and flag low-confidence candidates instead of auto-removing.
- A refactor claimed to be "faster" or "lighter" needs a before-baseline measured under the same conditions; without one, report the claim as a hypothesis. "Fewer lines" is not performance evidence.
- Undo a slice by re-editing or from a backup; no destructive git in a checkout that may be shared — follow the safe-code skill's `references/multi-session.md` (Shared-checkout rules).

If widespread dead code is detected beyond the immediate refactor area, invoke the `codebase-pruner` skill for a full repo dead code audit.

### 4. Post-Change Review

Before syncing docs:

- Run `codegraph sync` + `codegraph affected <changed files>` if an index is available, and run the tests it lists when blast radius is non-trivial.
- Read changed files directly and remove accidental unused imports or stale exports.
- Run the narrowest useful verification command.

### 5. Sync Docs Before Finishing

After real code changes, update the continuity files that exist in `.safe-code/`, and `AGENTS.md` per Step 0.5. When running under safe-code, draft these updates in `.safe-code/SESSION.md` instead and apply them on `/safe-code --save`:

- `AGENTS.md` (repo root) — current state, key decisions, blockers, handoff notes
- `safe-refactor-code.md` — repo-specific refactor constraints and recurring cleanup rules
- `MEMORY.md` — short current snapshot, active caveats, important paths
- `CHANGELOG.md` — releasable changes only; under safe-code the Keep-a-Changelog template, standalone today's dated section

### 6. Keep Changelog Shape Stable

Under safe-code, follow its Keep-a-Changelog template (the safe-code skill's `references/doc-templates.md`) and add entries only for releasable changes. Standalone, use this dated structure:

```md
## [YYYY-MM-DD]

### Added
- ...

### Changed
- ...

### Fixed
- ...

### Removed
- ...
```

- Reuse today's section if it already exists.
- Omit empty subsections when nothing belongs there.
- Do not add a changelog entry for read-only review or analysis turns.

### 7. Finish With a Hygiene Pass

Before closing:

- Remove unused imports introduced by the refactor.
- Remove helpers, exports, or files made dead by the refactor when confidence is high.
- Update stale file/path references in docs.
- Note any flagged but unremoved dead code in `safe-refactor-code.md` or `AGENTS.md`.

## What To Write

### `AGENTS.md` (repo root)

Update only the sections affected by the refactor. Prefer:

- Current repo state
- Important architectural decisions
- Known blockers or caveats
- Where future agents should start

### `safe-refactor-code.md`

Use this file for repo-specific refactor instructions such as:

- Safe areas to touch
- Dangerous files or generated outputs
- Required verification commands
- Cleanup conventions
- Recurring migration or sync pitfalls

### `MEMORY.md`

Keep this concise. Good contents:

- Active architecture snapshot
- Current source-of-truth files
- Known temporary workarounds
- Top follow-up items

### `CHANGELOG.md`

Record only meaningful repo changes. Keep entries user-facing and concise.

## Triggers

Typical requests that activate this skill:

- "safe refactor this repo"
- "clean up after this refactor"
- "update agents and changelog too"
- "remove dead code after changing this flow"
- "keep repo memory in sync while refactoring"
- "make this refactor safer for future agents"

## Design Vocabulary (use these terms exactly)

- **module** · **interface** (everything a caller must know — invariants, ordering, error modes — not just the signature) · **depth** (behaviour per unit of interface) · **seam** · **adapter** · **leverage** · **locality**.
- **Deletion test** for a suspected shallow module: imagine deleting it. If complexity vanishes, it was a pass-through — remove it. If complexity reappears across N callers, it earns its keep.
- One adapter is a hypothetical seam; two adapters is a real one. The interface is the test surface — needing to test past it means the module is the wrong shape.

