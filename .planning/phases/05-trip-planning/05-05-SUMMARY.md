---
phase: 05-trip-planning
plan: "05"
subsystem: planner
tags: [feasibility, editing, multi-day, tdd, gap-closure]
dependency_graph:
  requires:
    - 05-01 (FeasibilityEngine pure functions, DraftStop/DraftItinerary models, ItineraryDraftView structure)
    - 05-02 (MultiDaySetupView flat feasibility caller)
    - 05-03 (DaySection component, multiDayBody pattern)
    - 05-04 (per-day UI verification baseline)
  provides:
    - Per-day feasibility aggregation (PLAN-03 must-have)
    - Working multi-day drag-reorder and swipe-delete (PLAN-04 must-have)
    - Correct day-order-preserving sortIndex after any multi-day edit
  affects:
    - ItineraryDraftView (recalculateFeasibility, moveStop, multiDayBody)
    - FeasibilityEngine (new feasibilityWarnings helper)
    - MultiDaySetupView (flat-sum caller replaced)
    - DaySection (structural refactor to pure header)
tech_stack:
  added: []
  patterns:
    - TDD RED/GREEN per-task with xcodebuild test gates
    - Dictionary(grouping:by:) for per-day feasibility aggregation
    - Single List with per-day Sections for .onMove/.onDelete wiring
    - Day-local move via dayMap rebuild in dayNumber-ascending order
key_files:
  created: []
  modified:
    - TripTracker/Core/FeasibilityEngine.swift
    - TripTracker/Features/Planner/ItineraryDraftView.swift
    - TripTracker/Features/Planner/MultiDaySetupView.swift
    - TripTracker/Features/Planner/Components/DaySection.swift
    - TripTrackerTests/PlannerTests/FeasibilityTests.swift
    - TripTrackerTests/PlannerTests/ItineraryEditingTests.swift
decisions:
  - "DaySection refactored to pure header view; stops moved into multiDayBody Section's ForEach for .onMove wiring (see structural tradeoff section)"
  - "moveStop rebuilds draft.stops by iterating all days in dayNumber-ascending order rather than otherStops+dayStops prepend"
  - "feasibilityWarnings(for:) added as free function to FeasibilityEngine — no class, no namespace, matching the existing pure-function style"
metrics:
  duration: "~25 min"
  completed_date: "2026-06-19"
  tasks_completed: 3
  files_modified: 6
---

# Phase 05 Plan 05: Gap Closure (PLAN-03 + PLAN-04) Summary

Closed three blocking defects in the multi-day planner flow — per-day feasibility aggregation, day-order-preserving sortIndex reindexing, and live .onMove/.onDelete wiring in the multi-day stop list.

## What Was Built

**BLOCKER 3 (PLAN-03):** Added `feasibilityWarnings(for: [DraftStop])` to `FeasibilityEngine.swift` — a pure free function that groups stops by `dayNumber`, evaluates each day independently using the existing `checkExcessiveDriving`, `checkOverpackedStops`, and `checkBacktracking` pure functions, and concatenates the per-day results in day order. Rewired both flat-sum callers: `ItineraryDraftView.recalculateFeasibility` and `MultiDaySetupView`'s build block.

**BLOCKER 2 (PLAN-04):** Fixed `moveStop(for:dayNumber:from:to:)` to reorder only the target day's stops locally, then rebuild `draft.stops` by iterating all days in `dayNumber`-ascending order (via a `Dictionary(grouping:)` round-trip). The previous `otherStops + dayStops` approach prepended all other days regardless of their dayNumber, making the flat `updateSortIndexes()` assign wrong ranges. The new approach gives day-1 stops sortIndex 0..n1-1, day-2 stops n1..n1+n2-1, etc. — contiguous ranges preserving global day order.

**BLOCKER 1 (PLAN-04):** Refactored `DaySection` from a card-with-VStack (dead closures never invoked) to a pure Section header view. Converted `multiDayBody` from a `ForEach`-of-`DaySection`-cards inside a `ScrollView` to a single `List` with one `Section` per dayNumber. Each Section's `ForEach` now has `.onMove(perform:)` for drag-reorder and `.swipeActions` for swipe-to-delete, with callbacks routed to `viewModel.moveStop(for:)` / `viewModel.deleteStop(for:)` + `recalculateFeasibility`.

## Structural Tradeoff: Single List vs Independent Cards

**Previous approach:** `ScrollView > ForEach > DaySection` (a card `VStack` with rounded corners per day). Visually clean per-day cards but `.onMove`/`.onDelete` were dead — SwiftUI requires these modifiers on a `ForEach` that is a direct child of a `List`.

**Chosen approach:** A single `List` with `Section(header: DaySection(...)) { ForEach(...).onMove.swipeActions }`. This loses the rounded-corner card visual for multi-day trips (replaced by inset-grouped list rows), but it is the correct SwiftUI solution for working drag-reorder across multiple day sections without a `UIViewRepresentable` wrapper.

**Why not UIKit wrapper:** The plan called for native SwiftUI parity with `singleDayBody`. A `UIViewRepresentable` around `UITableView` would add significant complexity, require manual edit mode forwarding, and create a two-path maintenance burden. The List/Section approach is smaller, uses the same `EditButton`/`isEditMode` binding already wired, and matches Apple's documented pattern.

**Cost accepted:** Multi-day stops use inset-grouped list style instead of floating cards. The day header (`DaySection`) retains the badge + editable label. This is a presentation-layer regression noted for future UI polish (not a functional regression).

## Commits

| Task | Commit | Description |
|------|--------|-------------|
| Task 1 RED | 3c0ccce | test(05-05): add failing per-day feasibility aggregation tests |
| Task 1 GREEN | d7503d0 | feat(05-05): add per-day feasibility aggregation helper |
| Task 2 RED | 489df0a | test(05-05): add failing multi-day move/delete sortIndex tests |
| Task 2 GREEN | e8d9926 | feat(05-05): fix moveStop to rebuild draft in dayNumber-ascending order |
| Task 3 | 59d54c8 | feat(05-05): wire multi-day drag-reorder and swipe-delete via List/Section |

## Deviations from Plan

None — plan executed exactly as written. All three blockers resolved in order, matching the action descriptions.

## Test Coverage

| Suite | Tests | Added | Status |
|-------|-------|-------|--------|
| FeasibilityTests | 16 total (10 original + 6 new) | 6 per-day aggregation tests | All pass |
| ItineraryEditingTests | 5 total (2 original + 3 new) | 3 multi-day move/delete tests | All pass |

New FeasibilityTests cover: 3-day/2h-per-day produces no excessiveDriving, 1-day/7h produces one, 8-stop day produces one overpacked, cross-day-only backtrack produces none, within-day detour produces one, empty stops produces none.

New ItineraryEditingTests cover: in-day-2 move leaves day 1 and 3 intact, global sortIndex is 0..n-1 with day-order preserved, delete day-local index 0 removes correct stop.

## Known Stubs

None introduced in this plan.

## Threat Flags

None — no new network endpoints, auth paths, or file access patterns introduced.

## Self-Check

- [x] FeasibilityEngine.swift contains `feasibilityWarnings` with `dayNumber` grouping
- [x] No `import SwiftData` in FeasibilityEngine.swift
- [x] `ItineraryDraftView.recalculateFeasibility` no longer flat-sums across all days
- [x] `MultiDaySetupView` no longer flat-sums across all days
- [x] `DaySection.body` is a pure header HStack (no stop rows, no bare ForEach without gesture)
- [x] `multiDayBody` uses single List with per-day Section + ForEach + `.onMove` + `.swipeActions`
- [x] `singleDayBody` unchanged
- [x] `moveStop` no longer uses `otherStops + dayStops`
- [x] All 21 FeasibilityTests pass
- [x] All 5 ItineraryEditingTests pass
- [x] xcodebuild build succeeds

## Self-Check: PASSED
