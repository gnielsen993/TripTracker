---
phase: 5
slug: trip-planning
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-06-18
---

# Phase 5 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.
> Derived from `05-RESEARCH.md` § Validation Architecture.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`) + XCTest for SwiftData container helpers |
| **Config file** | none — Xcode test target (`TripTrackerTests`) |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:TripTrackerTests/PlannerTests` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| **Estimated runtime** | ~60–120 seconds (simulator boot + suite) |

---

## Sampling Rate

- **After every task commit:** Run quick run command (`-only-testing:TripTrackerTests/PlannerTests`)
- **After every plan wave:** Run full suite (all existing + new planner tests green)
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** ~120 seconds

---

## Per-Task Verification Map

> Task IDs are assigned by the planner. Rows below map phase requirements to the
> test type and command established in research; the planner must attach an
> `<automated>` verify (or a Wave 0 dependency) to each implementing task.

| Requirement | Behavior | Test Type | Automated Command (suffix after `xcodebuild test … -only-testing:TripTrackerTests/PlannerTests/`) | File Exists | Status |
|-------------|----------|-----------|----------------------------------------------------------|-------------|--------|
| PLAN-01 | Day-trip generation: radius filter, 4–5 stop cap, nearest-neighbor order | unit | `DayTripGenerationTests` | ❌ W0 | ⬜ pending |
| PLAN-01 | Drive-time estimate: haversine distance / avg-speed | unit | `RoutingServiceTests` | ❌ W0 | ⬜ pending |
| PLAN-02 | Multi-day clustering: k groups, must-include anchoring, day labels | unit | `MultiDayClusteringTests` | ❌ W0 | ⬜ pending |
| PLAN-03 | Feasibility: driving threshold, overpacked, backtracking heuristic | unit | `FeasibilityTests` | ❌ W0 | ⬜ pending |
| PLAN-04 | Stop reorder: sortIndex update after move + recalc | unit | `ItineraryEditingTests` | ❌ W0 | ⬜ pending |
| PLAN-05 | Google Maps URL construction: waypoints pipe format + params | unit | `MapExportTests` | ❌ W0 | ⬜ pending |
| PLAN-06 | Mark complete: all itinerary SavedPlace → .visited + end date | unit (in-memory SwiftData) | `TripCompletionTests` | ❌ W0 | ⬜ pending |
| PLAN-01–06 | SchemaV4 round-trip: save TripPlan + ItineraryItem, fetch, sortIndex order | integration (in-memory container) | `SchemaV4Tests` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/PlannerTests/DayTripGenerationTests.swift` — RED stubs for PLAN-01 generation logic
- [ ] `TripTrackerTests/PlannerTests/RoutingServiceTests.swift` — RED stubs for haversine drive-time estimate
- [ ] `TripTrackerTests/PlannerTests/MultiDayClusteringTests.swift` — RED stubs for PLAN-02 clustering
- [ ] `TripTrackerTests/PlannerTests/FeasibilityTests.swift` — RED stubs for PLAN-03 all three checks
- [ ] `TripTrackerTests/PlannerTests/ItineraryEditingTests.swift` — RED stubs for PLAN-04 reorder/sortIndex
- [ ] `TripTrackerTests/PlannerTests/MapExportTests.swift` — RED stubs for PLAN-05 URL construction
- [ ] `TripTrackerTests/PlannerTests/TripCompletionTests.swift` — RED stubs for PLAN-06 status update
- [ ] `TripTrackerTests/PlannerTests/SchemaV4Tests.swift` — RED stubs for SchemaV4 round-trip
- [ ] `TripTrackerTests/Mocks/MockRoutingService.swift` — mock `RoutingService` protocol conformance (no live MKDirections)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| `MKDirections.calculate()` live routing refine | PLAN-01 / PLAN-04 | Network/system call — never in unit tests (D-06); mocked via `MockRoutingService` | On simulator, open a committed trip; confirm drive-time labels refine from `~estimated` to routed values; kill network → labels stay with `~estimated` marker (D-07) |
| Apple Maps export `MKMapItem.openMaps(with:launchOptions:)` (3+ stops) | PLAN-05 | System launch call; 3+-stop chaining behavior unconfirmed (research A1) | On simulator, export a 4-stop trip to Apple Maps; observe whether it opens a multi-stop route or pins only — informs adaptive-format fallback |
| Google Maps export `UIApplication.shared.open()` | PLAN-05 | System launch call | On simulator/device with and without Google Maps installed; confirm app-scheme vs web-URL fallback both open the route |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 120s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
