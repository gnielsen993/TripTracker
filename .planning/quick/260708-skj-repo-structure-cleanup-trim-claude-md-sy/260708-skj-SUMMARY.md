---
quick_id: 260708-skj
slug: repo-structure-cleanup-trim-claude-md-sy
status: complete
mode: quick
completed: 2026-07-09
---

# Quick Task 260708-skj: Repo structure cleanup — Summary

Brought TripTracker's meta/setup layer on par with FitnessTracker & ParkedUp.
Hygiene + drift fixes only; no app-source logic touched. Executed inline on the
main tree (not worktree-isolated) because several items act on untracked/
gitignored files that a worktree merge cannot carry, and one edits CLAUDE.md
itself.

## What changed

| # | Task | Result | Commit |
|---|------|--------|--------|
| 1 | Trim CLAUDE.md | Cut Technology-Stack→Sources dump + empty Conventions/Architecture/Skills stubs. 402→264 lines. Kept Project, GSD Workflow Enforcement, Developer Profile. Content preserved in `.planning/research/STACK.md` (canonical). | 671ecbb |
| 2 | Symlink AGENTS.md | `AGENTS.md` → symlink to `CLAUDE.md` (git mode 120000). Zero-drift, FitnessTracker pattern. | ab38a7a |
| 3 | Archive legacy docs | `git mv` plan1-3.md, App-Triage.md, Inspiration-Notes.md → `docs/archive/`. docs/ root now curated. | 2b601b5 |
| 4 | Shared Xcode scheme | Authored `xcshareddata/xcschemes/TripTracker.xcscheme` (none existed). App+tests+uitests wired. Verified `xcodebuild -list`. | d2177ce |
| 5 | Track real untracked files | Committed ShareExtension `PrivacyInfo.xcprivacy` + phase-07 `07-VERIFICATION.md`. | 7e06881, 92f14ea |
| 6 | Delete disk cruft | Removed orphaned `.claude/worktrees/agent-a37…` skeleton, stale `scheduled_tasks.lock`, 7 stray `.DS_Store`. Gitignored → disk-only. | (no commit) |

## Verification
- `grep -c "Confidence Levels" CLAUDE.md` → 0; keep-sections all present (1 each).
- `readlink AGENTS.md` → `CLAUDE.md`; `git ls-files -s` shows mode 120000.
- `docs/` root: APP-REVIEW-CHECKLIST.md, LAUNCH-RUNBOOK.md, archive/, releases/.
- `xcodebuild -list` → `TripTracker` scheme present.
- `git status` clean except the quick-task artifacts.

## Deliberately NOT done (out of scope, confirmed)
- Did not push the 368 unpushed commits to origin (release decision).
- Did not archive phase folders (FitnessTracker also keeps shipped phases live).
- Did not add LICENSE/.editorconfig (neither reference repo has them).
- Did not prune settings.local.json (risky, low value).

## Follow-up notes
- The trimmed GSD blocks in CLAUDE.md are marker-driven injection points. A future
  `gsd-docs-update` regen could re-inject the Stack/Conventions/Architecture/Skills
  blocks. If that recurs, disable those sources in the docs-sync config.
- README.md is still absent (ParkedUp has one, FitnessTracker does not) — optional
  polish, left for the user to decide.
