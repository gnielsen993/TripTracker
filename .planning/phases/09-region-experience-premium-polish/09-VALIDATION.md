---
phase: 9
slug: region-experience-premium-polish
status: draft
nyquist_compliant: true
wave_0_complete: false
created: 2026-07-05
---

# Phase 9 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.
> Sourced from RESEARCH.md §Validation Architecture and each plan's `<verify>` blocks.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (swift-testing) — `@MainActor struct …Tests` + `makeContainer()` pattern |
| **Config file** | None — Xcode scheme discovers tests |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:TripTrackerTests/<Suite> 2>&1 | tail -20` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | tail -30` |
| **Build-only command** | `xcodebuild build -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | tail -12` |
| **Estimated runtime** | ~90–150 seconds full suite (simulator boot + build dominates) |

**Suite name caution (MEMORY):** `-only-testing` filters on the swift-testing struct name, not the folder. A wrong name runs zero tests but still reports TEST SUCCEEDED (false green). Confirm each suite name matches the `struct …Tests` declaration.

---

## Sampling Rate

- **After every task commit:** Run the quick command for the suite the task touches (or the build-only command for UI-wiring tasks with no unit assertion).
- **After every plan wave:** Run the full suite command.
- **Before `/gsd:verify-work`:** Full suite must be green.
- **Max feedback latency:** ~150 seconds (full suite).

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 09-01-01 | 01 | 1 | P2-1,2,3,4,6 | T-09-01 / T-09-SC | Contracts/tokens only; no input surface | build | `xcodebuild build … 2>&1 | tail -15` | ✅ (creates CanonicalRegion.swift, Theme.swift edit) | ⬜ pending |
| 09-01-02 | 01 | 1 | P2-1,2,3,4 | T-09-01 | RED test suites; no behavior yet | unit (RED) | `xcodebuild test … -only-testing:TripTrackerTests/RegionBrowserTests -only-testing:TripTrackerTests/ClusterBubbleTests -only-testing:TripTrackerTests/PlacesSearchTests -only-testing:TripTrackerTests/CelebrationTests 2>&1 | tail -25` | ❌ W0 (this task creates all four) | ⬜ pending |
| 09-02-01 | 02 | 2 | P2-1 | T-09-02 / T-09-03 | regionFilter session-only, no persistence | unit | `xcodebuild test … -only-testing:TripTrackerTests/RegionBrowserTests -only-testing:TripTrackerTests/CoreSaveLoopTests/FilterStateTests 2>&1 | tail -20` | ✅ (RegionBrowserTests from 09-01) | ⬜ pending |
| 09-02-02 | 02 | 2 | P2-1 | — | N/A (presentation) | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-02-03 | 02 | 2 | P2-1 | — | N/A (presentation) | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-03-01 | 03 | 3 | P2-2 | T-09-04 / T-09-05 | Cluster counts local-only, memoized recompute | unit | `xcodebuild test … -only-testing:TripTrackerTests/ClusterBubbleTests 2>&1 | tail -20` | ✅ (ClusterBubbleTests from 09-01) | ⬜ pending |
| 09-03-02 | 03 | 3 | P2-2 | T-09-05 | Recompute only in onMapCameraChange(.onEnd) | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-04-01 | 04 | 3 | P2-3 | T-09-06 | Search text is #Predicate value param, not interpolated | unit | `xcodebuild test … -only-testing:TripTrackerTests/PlacesSearchTests 2>&1 | tail -20` | ✅ (PlacesSearchTests from 09-01) | ⬜ pending |
| 09-04-02 | 04 | 3 | P2-3 | — | N/A (presentation) | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-04-03 | 04 | 3 | P2-5 | T-09-07 | @AppStorage key non-secret | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-05-01 | 05 | 4 | P2-4 | T-09-08 | Overlay non-interactive, auto-dismiss | unit | `xcodebuild test … -only-testing:TripTrackerTests/CelebrationTests 2>&1 | tail -20` | ✅ (CelebrationTests from 09-01) | ⬜ pending |
| 09-05-02 | 05 | 4 | P2-4 | T-09-08 / T-09-09 | Passport message local-only; snapshot-before-mutation | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-06-01 | 06 | 5 | P2-6 | T-09-10 | 1:1 token swap, no logic change | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-06-02 | 06 | 5 | P2-6 | T-09-10 | 1:1 token swap, no logic change | build | `xcodebuild build … 2>&1 | tail -12` | ✅ | ⬜ pending |
| 09-06-03 | 06 | 5 | P2-6 | T-09-10 | 1:1 token swap; full-suite regression gate | full suite | `xcodebuild test … 2>&1 | tail -30` | ✅ (phase-wide gate) | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

**Sampling continuity check:** No run of 3 consecutive tasks is build-only. Wave 2 (09-02) opens with a unit run; Wave 3 has a unit run in each of 09-03/09-04; Wave 4 opens with a unit run; Wave 5 closes on the full suite. Build-only wiring tasks are always adjacent to a unit-verified task in the same plan/wave.

---

## Wave 0 Requirements

Wave 0 lives inside plan 09-01 Task 2 (RED suites). The following files do not exist yet and are created there:

- [ ] `TripTrackerTests/RegionBrowserTests/RegionBrowserTests.swift` — RED for P2-1 chip derivation (`deriveChips`, `CanonicalRegion` equality)
- [ ] `TripTrackerTests/RegionBrowserTests/ClusterBubbleTests.swift` — RED for P2-2 cluster geometry (`computeClusters`)
- [ ] `TripTrackerTests/PlacesTests/PlacesSearchTests.swift` — RED for P2-3 search + grouping (`placeMatchesSearch`, `groupSectionTitle`)
- [ ] `TripTrackerTests/TrackingTests/CelebrationTests.swift` — RED for P2-4 milestone detection (`isMilestoneNewState`)

All four follow the `@MainActor struct …Tests` + `makeContainer()` pattern established in `MarkVisitedTests.swift`, `RegionHeaderTests.swift`. No framework install needed (Swift Testing ships with Xcode).

**Cross-version cast caution (MEMORY):** Test containers must use the same SchemaVN as the type the test fetches. SchemaV4 is frozen this phase — reuse the existing `makeContainer()` helper; do not spin a fresh schema in these suites.

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| `hasSeenImportTip` flag defaults false; flips true on dismiss | P2-5 | @AppStorage + first-launch UI state; not unit-observable without a UI-test harness | Fresh install → Places tab empty state shows ImportTipCard → tap "Got it" → card disappears → relaunch → card stays gone |
| Cluster zoom threshold (`clusterZoomThreshold = 10.0`) feels right | P2-2 (RESEARCH Open Q3 RESOLVED) | Visual judgement across real geography; not asserted in unit tests | Load ~500 test places across Utah/PNW/Iceland on simulator; zoom out → bubbles appear at country/state level, not too fine/coarse; adjust the constant if wrong |
| Celebration spring + haptic feel correct on device | P2-4 | Haptics and spring timing are perceptual; simulator has no haptics | On a physical device, mark a place/park visited → feel the `.success` haptic + see the inline spring; mark first place in a new state → full passport stamp overlay |
| Reduce Motion crossfade fallback | P2-4 (D-15) | Accessibility toggle + perceptual | Settings → Accessibility → Reduce Motion ON → mark visited → stamp crossfades (no spring), haptic still fires |
| Token sweep produced no visual regression | P2-6 | Visual parity check; grep proves tokens present but not that they look right | Spot-check Planner Form screens, empty states, and map pill after 09-06 — colors/fonts match the theme, nothing washed out or mis-sized |

---

## Validation Sign-Off

- [x] All tasks have `<automated>` verify or Wave 0 dependencies (every task maps to a build or unit command; the four RED suites are created in 09-01 Task 2)
- [x] Sampling continuity: no 3 consecutive tasks without an automated unit/full-suite verify (see continuity check above)
- [x] Wave 0 covers all MISSING references (four RED suites listed, created in 09-01 Task 2)
- [x] No watch-mode flags (all commands are single-shot `xcodebuild` with `tail`)
- [x] Feedback latency < 150s (full suite)
- [x] `nyquist_compliant: true` set in frontmatter

**Approval:** approved 2026-07-05
