---
phase: 08-ux-repair
plan: "01"
subsystem: Map
tags: [navigation, layout, SwiftUI, MapKit, TDD]
dependency_graph:
  requires: []
  provides: [compact-pill-layout, map-peek-card-navigation, map-list-row-navigation]
  affects: [SavedPlacesMapView, MapPlaceListContent, QuickActionPill]
tech_stack:
  added: []
  patterns: [file-level-free-function, onChange-transaction-decoupling, onRowTap-closure]
key_files:
  created:
    - TripTrackerTests/NavigationTests/MapNavigationTests.swift
  modified:
    - TripTracker/Features/Map/SavedPlacesMapView.swift
decisions:
  - "Decouple navigationTarget set from selectedPlace clear using .onChange(of: navigationTarget) to avoid a same-transaction race that cancels .navigationDestination push"
  - "Extract selectPlaceForNavigation as file-level free function (matches existing filterByViewport / regionLabel pattern) for testability without UI harness"
  - "Thread onRowTap closure through MapPlaceListContent init rather than adding a second NavigationStack or using NavigationLink(value:) inside the sheet subview"
metrics:
  duration: "~35 min"
  completed: "2026-07-04"
  tasks_completed: 2
  files_changed: 3
---

# Phase 8 Plan 01: Map UX Repair — Pill + Navigation Summary

Repaired the Map tab's first-screen experience: the QuickActionPill is now a compact horizontal capsule that cannot occlude the map center, and PlaceDetailView is reachable from both the pin peek card and the sheet place-list rows.

## Tasks

### Task 1: Constrain QuickActionPill to compact horizontal capsule
**Commit:** d0730b5

Applied `.fixedSize(horizontal: false, vertical: true)` to the pill's root `HStack` and added explicit `.frame(width: 1, height: 36)` to both vertical `Divider`s. The root cause was that the `.overlay(alignment: .bottom)` parent was proposing full screen height to the HStack, which the `Divider`s eagerly accepted, inflating the Capsule background to a ~70% screen slab. Both fixes are required: `fixedSize` collapses the HStack to content height, and the explicit Divider height ensures no layout proposal can re-expand them.

**Files:** `TripTracker/Features/Map/SavedPlacesMapView.swift`

**Human-verify note:** On the running app, the pill renders as a three-button horizontal capsule near the bottom of the map. A saved pin at the map center is fully visible and tappable without the pill blocking it.

### Task 2: Make peek card AND list rows navigate to PlaceDetailView
**Commit:** a9c0821

**Symptom A (peek card):** The original peek-card Button action called `navigationTarget = place` and `selectedPlace = nil` in the same closure. The `selectedPlace` binding is shared with `Map(selection:)`, so clearing it in the same SwiftUI transaction as setting `navigationTarget` cancelled the `.navigationDestination(item: $navigationTarget)` push before it could start. Fix: set only `navigationTarget` in the Button closure; move `selectedPlace = nil` to `.onChange(of: navigationTarget) { _, newValue in if newValue != nil { selectedPlace = nil } }` so the dismissal runs in a separate transaction.

**Symptom B (list rows):** `MapPlaceListContent`'s `ForEach` rendered bare `PlaceCardView(place:)` with no tap gesture. Fix: added `onRowTap: (SavedPlace) -> Void` parameter to `MapPlaceListContent`'s `init` and body; each `ForEach` row is now wrapped in a `Button(.plain)` that calls `onRowTap(place)`. The call site in `SavedPlacesMapView` passes `onRowTap: { place in navigationTarget = selectPlaceForNavigation(place) }`, routing through the same `navigationDestination` as the peek card.

**Testable helper:** Extracted `selectPlaceForNavigation(_ place: SavedPlace) -> SavedPlace` as a file-level free function (mirroring `filterByViewport`/`regionLabel`). Tests assert: (1) returns the exact same instance, (2) preserves the place name, (3) result is unaffected when `selectedPlace` is cleared afterwards, (4) distinct places produce distinct targets.

**Files:** `TripTracker/Features/Map/SavedPlacesMapView.swift`, `TripTrackerTests/NavigationTests/MapNavigationTests.swift`

**Human-verify note:** On the running app, tapping a pin's peek card pushes PlaceDetailView. Scrolling the sheet's place list and tapping any row also pushes PlaceDetailView via the same navigation stack.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] PlaceType.landmark does not exist**
- **Found during:** Task 2 — writing MapNavigationTests
- **Issue:** Used `.landmark` as a `PlaceType` case in the test; `PlaceType` has no such case (valid cases: hike, restaurant, lodging, viewpoint, activity, city, park, pullOff, other)
- **Fix:** Replaced `.landmark` with `.viewpoint` in `selectPlaceForNavigationWorksForMultipleDistinctPlaces` test
- **Files modified:** `TripTrackerTests/NavigationTests/MapNavigationTests.swift`
- **Commit:** included in a9c0821

**2. [Rule 3 - Blocker] Secrets.xcconfig missing in worktree**
- **Found during:** Task 2 — first build attempt
- **Issue:** Worktrees share the git tree but not gitignored files; `Secrets.xcconfig` is gitignored so it was absent from the worktree, causing xcodebuild to fail with "Unable to open base configuration reference file"
- **Fix:** Created a stub `Secrets.xcconfig` with `NPS_API_KEY = DEMO_KEY` in the worktree root (not staged/committed — gitignored)
- **Files modified:** `Secrets.xcconfig` (worktree-local, not committed)

## Known Stubs

None. Both navigation paths are fully wired.

## Threat Flags

No new network endpoints, auth paths, or trust-boundary changes. Navigation is pure in-process state with locally-owned SwiftData objects.

## Self-Check: PASSED

- `TripTracker/Features/Map/SavedPlacesMapView.swift` — modified, committed in d0730b5 + a9c0821
- `TripTrackerTests/NavigationTests/MapNavigationTests.swift` — created, committed in a9c0821
- Commits d0730b5 and a9c0821 verified in `git log`
- MapNavigationTests: 4/4 tests pass (TEST SUCCEEDED)
- Build: ** BUILD SUCCEEDED **
