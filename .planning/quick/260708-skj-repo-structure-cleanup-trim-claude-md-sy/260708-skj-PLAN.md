---
quick_id: 260708-skj
slug: repo-structure-cleanup-trim-claude-md-sy
status: planned
mode: quick
created: 2026-07-09
---

# Quick Task 260708-skj: Repo structure cleanup

Bring TripTracker's meta/setup layer on par with FitnessTracker & ParkedUp
(the reference "best works"). Hygiene + drift fixes only — no app-source logic
changes. Decisions were confirmed with the user up front:

- AGENTS.md → **symlink** to CLAUDE.md (FitnessTracker zero-drift pattern)
- CLAUDE.md GSD research dump → **cut** (canonical copy already in `.planning/research/STACK.md`)
- Legacy pre-GSD docs → **archive** to `docs/archive/`

## Tasks

### Task 1 — Trim CLAUDE.md
- files: `CLAUDE.md`
- action: Remove the auto-injected GSD blocks that are noise or duplicated
  elsewhere: `## Technology Stack` → `## Sources` (dup of `.planning/research/STACK.md`),
  and the empty placeholder stubs `## Conventions`, `## Architecture`,
  `## Project Skills`. Delete the enclosing `<!-- GSD:stack-* -->`,
  `<!-- GSD:conventions-* -->`, `<!-- GSD:architecture-* -->`,
  `<!-- GSD:skills-* -->` marker pairs. KEEP `## Project`,
  `## GSD Workflow Enforcement`, `## Developer Profile`.
- verify: `grep -c "Confidence Levels" CLAUDE.md` → 0; `grep -c "GSD Workflow Enforcement" CLAUDE.md` → 1
- done: CLAUDE.md is a curated constitution (~230 lines), no research dump.

### Task 2 — Symlink AGENTS.md → CLAUDE.md (after Task 1)
- files: `AGENTS.md`
- action: `git rm AGENTS.md`; `ln -s CLAUDE.md AGENTS.md`; stage the symlink.
- verify: `test -L AGENTS.md && readlink AGENTS.md` → `CLAUDE.md`
- done: zero-drift mirror; DoD §5 "AGENTS.md and CLAUDE.md stay mirrored" satisfied permanently.

### Task 3 — Archive pre-GSD docs
- files: `docs/plan1.md`, `docs/plan2.md`, `docs/plan3.md`, `docs/App-Triage.md`, `docs/Inspiration-Notes.md`
- action: `git mv` each into `docs/archive/`.
- verify: `ls docs/archive/` lists all five; `docs/` root no longer holds them.
- done: docs/ root curated like FitnessTracker/ParkedUp; history preserved via git mv.

### Task 4 — Add shared Xcode scheme
- files: `TripTracker.xcodeproj/xcshareddata/xcschemes/TripTracker.xcscheme`
- action: Author a shared scheme (none exists in xcuserdata to promote). App target
  blueprint `5FF7F1342FB3A7CA009C2E9B`, tests `5FF7F1412FB3A7CC009C2E9B`,
  uitests `5FF7F14B2FB3A7CC009C2E9B`, container `TripTracker.xcodeproj`.
- verify: scheme opens in Xcode; `xcodebuild -list` shows `TripTracker` scheme.
- done: scheme is versioned (ParkedUp pattern) — reproducible builds/CI.

### Task 5 — Commit untracked real files
- files: `TripTrackerShareExtension/PrivacyInfo.xcprivacy`, `.planning/phases/07-navigation-ia-overhaul/07-VERIFICATION.md`
- action: `git add` and commit both (real privacy manifest + real phase verification report).
- done: no stray untracked real artifacts in `git status`.

### Task 6 — Delete disk cruft (no git)
- action: `rm -rf .claude/worktrees/agent-a37d35fd58a0fd286` (orphaned, not a
  registered worktree), `rm -f .claude/scheduled_tasks.lock` (stale), and stray
  `.DS_Store` files. All are gitignored → disk-only, no commit.
- done: cruft gone from disk.

## Explicitly OUT of scope
- Do NOT push to origin (368 unpushed commits — a release decision).
- Do NOT archive phase folders (FitnessTracker also leaves shipped phases live).
- Do NOT add LICENSE/.editorconfig (neither reference repo has them).
- Do NOT prune settings.local.json (risky, low value).
