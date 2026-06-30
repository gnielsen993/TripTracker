---
phase: 7
slug: navigation-ia-overhaul
status: draft
nyquist_compliant: true
wave_0_complete: false
created: 2026-06-28
---

# Phase 7 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`) — confirmed in `ViewportPredicateTests.swift`, `StatsComputationTests.swift` |
| **Config file** | None explicit — Xcode scheme `TripTracker` drives test target `TripTrackerTests` |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -only-testing:TripTrackerTests/NavigationTests` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro'` |
| **Estimated runtime** | ~90 seconds (full suite incl. simulator boot) |

---

## Sampling Rate

- **After every task commit:** Run `xcodebuild build -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro'` (compile gate — most tasks here are UI re-wiring)
- **After every plan wave:** Run `xcodebuild test ... -only-testing:TripTrackerTests/NavigationTests` (pure-logic suite)
- **Before `/gsd:verify-work`:** Full suite green + on-simulator manual checks for NAV-01..NAV-05 and the D-08 drag interaction
- **Max feedback latency:** ~90 seconds

> This phase is UI-heavy: most NAV requirements are verified by on-simulator interaction, not unit tests. The two pure-logic seams (`regionLabel()`, `BottomSheetView.bottomInset` arithmetic) carry the automated coverage; everything else is a manual on-simulator check, captured below.

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| W0 | 00 | 0 | NAV-04 / D-05 | — | N/A | unit (stub) | `xcodebuild test ... -only-testing:TripTrackerTests/NavigationTests` | ❌ W0 | ⬜ pending |
| NAV-01-grep | — | 1 | NAV-01 | — | N/A | grep gate | `! grep -rq "HomeView" TripTracker/ --include="*.swift"` | ✅ | ⬜ pending |
| NAV-01-ui | — | 1 | NAV-01 | — | N/A | manual | On-simulator: launch lands on Map tab; no Home tab in bar | N/A | ⬜ pending |
| NAV-02-ui | — | 2 | NAV-02 | — | N/A | manual | On-simulator: pill shows Save/Plan(/Import); Save→AddPlace, Plan→Planner tab | N/A | ⬜ pending |
| NAV-03-grep | — | 1 | NAV-03 | — | N/A | grep gate | `! grep -rq '"Tracking"' TripTracker/ --include="*.swift"` (user-facing strings; project-wide after the Plan 03 audit) | ✅ | ⬜ pending |
| NAV-03-ui | — | 1 | NAV-03 | — | N/A | manual | On-simulator: tab + nav titles read "Passport" | N/A | ⬜ pending |
| NAV-04-logic | — | 1 | NAV-04 / D-08 | — | N/A | unit | `xcodebuild test ... -only-testing:TripTrackerTests/NavigationTests` (bottomInset arithmetic) | ❌ W0 | ⬜ pending |
| NAV-04-ui | — | 2 | NAV-04 | — | N/A | manual | On-simulator: Passport sheet peeks above tab bar, grabbable into full; parks/trails reachable | N/A | ⬜ pending |
| NAV-04-region | — | 2 | D-05 | — | N/A | unit | `regionLabel()` returns nil for indeterminate, majority region when >50% agree | ❌ W0 | ⬜ pending |
| NAV-05-ui | — | 2 | NAV-05 | — | N/A | manual | Fresh install / empty data: Passport shows guided empty state w/ CTA | N/A | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

*(Task IDs finalize when PLAN.md files exist; this map binds requirements→test type and is the Nyquist contract.)*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` — stubs + cases for `regionLabel(for:visibleRegion:)` pure logic (D-05 / NAV-04 region header). RED on the majority-region assertion against a nil-returning stub; **compiles GREEN** (stub resolves the symbol).
- [ ] `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` — `bottomInset` arithmetic for D-08 fix (`49 + safeAreaInsets.bottom`). **Self-contained and GREEN-passing in Wave 0** via a LOCAL pure helper (`bottomSheetTargetOffset`, 616 at inset 83 / 699 at inset 0); it does NOT `@testable import` any not-yet-existing production symbol, so the `TripTrackerTests` target compiles after Wave 0.

> **Wave 0 is a compiling, non-broken state.** RegionHeaderTests is RED on assertions only (the `regionLabel()` stub exists so the symbol resolves); BottomSheetInsetTests is fully GREEN against its local arithmetic contract. Plan 01 turns RegionHeaderTests GREEN by implementing `regionLabel()`. Plan 02 adds the production `bottomSheetTargetOffset()` and proves its peek-offset formula equals the same 616/699 contract the Wave-0 local helper pins (via Plan 02's own acceptance criteria). At no point is the test target left non-compiling — this is why `nyquist_compliant: true`.

*New folder `NavigationTests` under existing `TripTrackerTests`; Swift Testing already installed (no framework install needed).*

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| App launches on Map tab; no Home tab in bar | NAV-01 | Tab-bar composition is SwiftUI runtime UI | Launch app → first tab is the saved-places map; count tabs = 5 (Map · Places · Passport · Planner · Settings) |
| Quick-actions pill renders & routes | NAV-02 | Tap routing through SwiftUI sheet/tab selection | Tap Save place → AddPlaceView sheet; tap Plan adventure → Planner tab selected |
| Passport sheet grabbable from tall peek | NAV-04 / D-08 | DragGesture + safe-area layout only observable at runtime | On Passport tab, sheet rests visibly above tab bar showing stat chips + "drag up" hint; drag handle up → full state shows parks & trails |
| Region header updates live on pan | D-05 | Camera-driven overlay only observable at runtime | Pan map across regions → header text "Region · N saved here" updates; no jank/network stall |
| Guided empty state on empty data | NAV-05 | Depends on empty `@Query` results at runtime | Fresh install (no visited places/parks/trails) → Passport shows globe + guidance card + CTA |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify, grep gate, or a Manual-Only row above
- [ ] Sampling continuity: compile gate per task; pure-logic suite per wave
- [ ] Wave 0 covers `regionLabel()` and `bottomInset` (the only pure-logic seams) AND leaves the test target compiling (BottomSheetInsetTests GREEN, RegionHeaderTests RED-on-assertions only)
- [ ] No watch-mode flags
- [ ] Feedback latency < 90s
- [x] `nyquist_compliant: true` — Wave 0 stubs/tests compile; no known-broken test-target state

**Approval:** pending
