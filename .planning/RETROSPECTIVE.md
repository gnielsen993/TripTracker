# Project Retrospective

*A living document updated after each milestone. Lessons feed forward into future planning.*

## Milestone: v1.0 — MVP

**Shipped:** 2026-07-07
**Phases:** 9 | **Plans:** 44 | **Timeline:** ~56 days (2026-05-12 → 2026-07-07), 370 commits

### What Was Built
- Versioned, sync-safe SwiftData foundation (VersionedSchema → SchemaV4) with strict Swift 6 concurrency, Sign in with Apple, and two-device CloudKit private-database sync.
- Core save-and-browse loop: fast manual capture, full-bleed Marker-only map, geographic/region filtering, list view, and a local 6-palette adventure theme.
- Adventure tracking: mark-visited, state/country fill map, national parks + trails checklists, live personal stats.
- On-device import pipeline: Share Extension → App Group → metadata extraction + KMZ/KML, with no place data sent off-device.
- Deterministic offline trip planner: day-trip generator, multi-day builder, feasibility engine, map export.
- Production hardening + premium polish: CloudKit Dev→Prod gate, JSON backup, map-first navigation overhaul, a hands-on UX-audit repair pass, and a region-experience layer (chips rail + camera jump + persistent filter, cluster density bubbles, Places search with region grouping, the app's first haptic celebration moment, and a theme-token cleanup).

### What Worked
- **TDD RED→GREEN across waves.** Phase 9 anchored four failing test suites in wave 1, then each went GREEN in the wave that owned its function (deriveChips→W2, computeClusters→W3, search→W3/04, milestone→W4). The post-merge test gate cleanly tracked progress: 8 failures → 6 → 1 → 0. RED failures at wave boundaries were expected signal, not noise.
- **Wave-based parallel execution with worktree isolation** kept independent plans (09-03 map / 09-04 places, zero file overlap) from colliding, and per-plan `files_modified` overlap checks staggered the plans that shared files into later waves.
- **Code review before verification caught real defects that contradicted locked decisions** — e.g. the region filter silently dropping places with nil countryCode (violated D-02's "nothing silently hidden"). 12/14 findings fixed; the 2 deferrals were justified (one explicit no-ship-blocker, one product decision).
- **Frozen-schema discipline** (freeze old enums, all-new-fields-optional, no `migrationPlan:`) held migrations stable across all 9 phases.

### What Was Inefficient
- **Background executor agents were denied Bash** in wave 3, so both parallel plans no-op'd and left empty orphan worktrees. Re-running them as foreground agents worked. Lesson banked below — prefer foreground executors in this session's permission mode.
- **The planner run hit a monthly spend limit mid-phase** and had to be resumed; the resume path (preserve valid plans, repair only the truncated one) worked but cost an extra round-trip.
- **A compound 8-clause `#Predicate` hit the Swift type-checker timeout** in Places search and had to be reworked as an in-memory post-@Query filter — acceptable at the ≤500-place scale but a detour discovered at execution time, not planning time.
- **`milestone.complete` auto-extracted garbage accomplishments** ("One-liner:" ×N) because SUMMARY.md files lack a clean one-liner field; MILESTONES.md had to be rewritten by hand.

### Patterns Established
- Marker-only map pins (MAP-08) with custom `Annotation` permitted ONLY for low-zoom cluster bubbles (D-05) — the single scoped exception, enforced by an acceptance-criteria grep (`grep -c "Annotation(" == 1`).
- Milestone/visited detection must snapshot the "before" Set of stateCodes BEFORE `markVisited()`, or the milestone never fires.
- Reduce Motion guard on every new animation: `reduceMotion ? .none/.opacity : .spring(...)`, haptic still fires.
- `-only-testing` filters on the swift-testing struct name (not the folder) — a wrong name runs zero tests but reports SUCCEEDED (false green). Always confirm the suite name matches the `struct …Tests` declaration.

### Key Lessons
1. **In this permission mode, run GSD executor agents in the foreground, not `run_in_background`** — background agents were denied Bash and silently no-op'd, leaving orphan worktrees. Foreground worktree agents work reliably.
2. **The post-merge test gate must be interpreted against the TDD wave plan** — in a RED-anchored phase, wave-1/-2 test failures are the designed outcome; only failures outside the expected RED suites are real regressions.
3. **Verify a `human_needed` verdict is genuinely perceptual before deferring** — haptics/spring feel can't be simulator-tested, so persisting them as HUMAN-UAT and advancing is correct; but confirm the code path is implemented (it was, 5/5 must-haves) so you're deferring the *check*, not the *work*.
4. **Cite decision IDs (`D-NN:`) in plan `must_haves`** — the decision-coverage gate greps for the literal token; substantively implementing a decision isn't enough to pass the gate.

### Cost Observations
- Model mix: planning on Opus, execution/research/review on Sonnet (balanced profile). Verifier and code-review on Sonnet.
- Notable: the single most expensive avoidable cost was the mid-phase planner spend-limit interruption; chunked planning (`--chunked`) would have bounded each planner run and made resume cheaper.

---

## Cross-Milestone Trends

### Process Evolution

| Milestone | Phases | Plans | Key Change |
|-----------|--------|-------|------------|
| v1.0 | 9 | 44 | Established GSD phase workflow: discuss → research → UI-spec → plan → wave-execute → review → verify. TDD + worktree isolation + code-review-before-verify became the standard loop. |

### Cumulative Quality

| Milestone | Swift LOC | Source Files | Test Discipline |
|-----------|-----------|--------------|-----------------|
| v1.0 | ~18,600 | 83 | TDD RED→GREEN; full unit suite green at close; zero third-party runtime deps added (MapKit/SwiftData/CloudKit only) |

### Top Lessons (Verified Across Milestones)

1. Freeze old schema enums + all-new-fields-optional + no `migrationPlan:` — the only stable SwiftData+CloudKit migration path. (Established v1.0; carry forward.)
2. On-device human verification is a real, recurring backlog category — 11 items accrued across v1.0. Budget device-testing time before, not after, milestone close.
