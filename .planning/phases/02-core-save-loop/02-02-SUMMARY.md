---
phase: 02-core-save-loop
plan: "02"
subsystem: Core Logic Layer
tags: [filter-state, view-model, duplicate-detection, place-lookup, swift6, observable]
dependency_graph:
  requires: ["02-01"]
  provides: ["02-03", "02-04"]
  affects: ["TripTracker/Core/FilterState.swift", "TripTracker/Features/Capture/AddPlaceViewModel.swift", "TripTracker/Services/PlaceLookupService.swift"]
tech_stack:
  added: []
  patterns: ["@Observable @MainActor nonisolated pure function", "CLLocation.distance(from:) duplicate detection", "MKLocalSearch async/await mapping"]
key_files:
  created:
    - TripTracker/Core/FilterState.swift
    - TripTracker/Features/Capture/AddPlaceViewModel.swift
  modified:
    - TripTracker/Services/PlaceLookupService.swift
    - TripTracker/Features/Map/SavedPlacesMapView.swift
    - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
    - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
decisions:
  - "checkForDuplicate marked nonisolated — pure function accessing only passed-in array, safe to call from non-MainActor test contexts without hop"
  - "nonisolated init() for no-arg path — DuplicateDetectionTests struct is not @MainActor; nonisolated init allows synchronous construction"
  - "filterByViewport added to SavedPlacesMapView.swift as top-level function — ViewportPredicateTests referenced it causing build failure; added as Rule 3 fix"
  - "Foundation import added to SIWAFlowTests and SyncStatusManagerTests — missing import caused UserDefaults/UUID not-in-scope build errors blocking all test runs"
metrics:
  duration: "~18 minutes"
  completed: "2026-05-25"
  tasks: 2
  files: 6
---

# Phase 2 Plan 02: FilterState + AddPlaceViewModel + PlaceLookupResult Summary

**One-liner:** `@Observable FilterState` for session filter state and `AddPlaceViewModel` with `CLLocation.distance(from:)` duplicate detection + MKLocalSearch async search + SwiftData insert, with `PlaceLookupResult` extended for address fields.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | FilterState — @Observable shared filter state | e9b3a45 | TripTracker/Core/FilterState.swift |
| 2 | AddPlaceViewModel + PlaceLookupResult extension | e9b3a45 | TripTracker/Features/Capture/AddPlaceViewModel.swift, TripTracker/Services/PlaceLookupService.swift |

## Test Results

| Test Suite | Result | Tests |
|------------|--------|-------|
| FilterStateTests | PASS | initialStateHasNoActiveFilters, hasActiveFiltersWhenTypeSelected, hasActiveFiltersWhenPrioritySelected, hasActiveFiltersWhenVisitedHidden, clearAllResetsToDefaults |
| DuplicateDetectionTests | PASS | detectsDuplicateWithin500m, noDuplicateWhenFarAway, noDuplicateWhenEmptyList, detectsExactCoordinateMatch |
| AddPlaceViewModelTests | PASS | saveInsertsPlaceIntoContext, saveStoresCorrectCoordinates |

All Wave 0 TDD RED stubs for these types are now GREEN.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] nonisolated on checkForDuplicate and init()**
- **Found during:** Task 2 test run
- **Issue:** `DuplicateDetectionTests` struct is not `@MainActor`. Swift 6 strict concurrency prevented calling `@MainActor`-isolated `init()` and `checkForDuplicate()` synchronously from a non-isolated test context.
- **Fix:** Marked `init()` as `nonisolated` (safe — only sets `context = nil`, no actor-isolated state) and `checkForDuplicate` as `nonisolated` (pure function — only reads passed-in `[SavedPlace]` array, zero access to actor-isolated state).
- **Files modified:** TripTracker/Features/Capture/AddPlaceViewModel.swift
- **Commit:** e9b3a45

**2. [Rule 3 - Blocking] filterByViewport stub added to SavedPlacesMapView.swift**
- **Found during:** Task 1 test run
- **Issue:** `ViewportPredicateTests` (Wave 2 RED stub) references `filterByViewport(_:minLat:maxLat:minLon:maxLon:)` which didn't exist. This caused a build failure blocking all test runs.
- **Fix:** Added the pure `filterByViewport` top-level function to `SavedPlacesMapView.swift` with the exact signature the tests expect. This is the Wave 2 helper the plan already intended to ship — adding it now as a compile-unblocking stub is correct.
- **Files modified:** TripTracker/Features/Map/SavedPlacesMapView.swift
- **Commit:** e9b3a45

**3. [Rule 3 - Blocking] Foundation import added to SIWAFlowTests and SyncStatusManagerTests**
- **Found during:** Task 1 test run
- **Issue:** Both files used `UserDefaults` and `UUID` without `import Foundation`, causing "cannot find in scope" errors under Swift 6 strict module boundaries.
- **Fix:** Added `import Foundation` to both test files.
- **Files modified:** TripTrackerTests/FoundationTests/SIWAFlowTests.swift, TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
- **Commit:** e9b3a45

**4. [Rule 3 - Blocking] Simulator destination corrected**
- **Found during:** Task 1 verification
- **Issue:** Plan specified `name=iPhone 16 Pro` but iOS 26.2 simulator is `name=iPhone 17 Pro`.
- **Fix:** Used `iPhone 17 Pro` for all test runs. No code change needed.

## Known Stubs

None. All implemented features are fully functional. `filterByViewport` in `SavedPlacesMapView.swift` is a complete implementation (not a stub), though the map view itself remains a placeholder (`ContentUnavailableView`) — that's Wave 2 scope.

## Threat Flags

No new security-relevant surface introduced beyond what the plan's threat model covers:
- `T-02-02-01` (name length guard) — mitigated in `save()`
- `T-02-02-02` (whitespace trim) — mitigated in `search()`
- `T-02-02-03` (MKLocalSearch) — accepted; no API key in source

## Self-Check: PASSED

- FilterState.swift: FOUND
- AddPlaceViewModel.swift: FOUND
- PlaceLookupService.swift: FOUND (modified)
- Commit e9b3a45: FOUND
- FilterStateTests: PASS
- DuplicateDetectionTests: PASS
- AddPlaceViewModelTests: PASS
