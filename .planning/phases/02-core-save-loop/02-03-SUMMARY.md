---
phase: 02-core-save-loop
plan: "03"
subsystem: Map Tab
tags: [map, bottom-sheet, filter-chips, marker-pins, viewport-filter, swift6, swiftui, mapkit]
dependency_graph:
  requires: ["02-01", "02-02"]
  provides: ["02-05", "02-06"]
  affects:
    - TripTracker/Features/Map/SavedPlacesMapView.swift
    - TripTracker/Features/Map/BottomSheetView.swift
    - TripTracker/Features/Map/FilterChipRow.swift
    - TripTracker/Features/Map/PlaceCardView.swift
    - TripTracker/App/TripTrackerApp.swift
tech_stack:
  added: []
  patterns:
    - "@Observable FilterState via @Environment injection"
    - "@Query subview-init pattern for filtering in MapPlaceListContent"
    - "Post-fetch in-memory viewport filter (filterByViewport free function)"
    - "DragGesture on Capsule handle only (not VStack) for bottom sheet"
    - "UnevenRoundedRectangle for top-rounded sheet surface"
    - "Marker-only pins with .tint() for visited/want-to-go distinction"
    - "Map(position:selection:) with .tag(place) for pin selection"
    - "onMapCameraChange(frequency: .onEnd) for viewport-automatic filtering (D-04)"
key_files:
  created:
    - TripTracker/Features/Map/BottomSheetView.swift
    - TripTracker/Features/Map/FilterChipRow.swift
    - TripTracker/Features/Map/PlaceCardView.swift
  modified:
    - TripTracker/Features/Map/SavedPlacesMapView.swift
    - TripTracker/App/TripTrackerApp.swift
decisions:
  - "DragGesture attached to Capsule handle only (RESEARCH.md Pitfall 4) — not VStack, which would conflict with ScrollView in Full state"
  - "filterByViewport defined as file-level free function (not inside struct) so ViewportPredicateTests can call it via @testable import"
  - "MapPlaceListContent named distinctly from PlacesView's list to avoid Wave 3 naming collision"
  - "FilterState injected at TripTrackerApp root (Rule 2 auto-fix) — required for SavedPlacesMapView to access via @Environment"
  - "Viewport filter is post-fetch in-memory (filterByViewport) not #Predicate with optional lat/lon chains"
metrics:
  duration: "~25 minutes"
  completed: "2026-05-25"
  tasks: 2
  files: 5
---

# Phase 2 Plan 03: Map Tab — BottomSheetView, FilterChipRow, PlaceCardView, SavedPlacesMapView Summary

**One-liner:** Full-bleed MapKit Map tab with two-state DragGesture bottom sheet, horizontal type chip filters, Marker pins tinted by visited/want-to-go status, and viewport-automatic place list filtering via `onMapCameraChange` + in-memory `filterByViewport`.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | BottomSheetView + FilterChipRow + PlaceCardView | b54ec16 | TripTracker/Features/Map/BottomSheetView.swift, FilterChipRow.swift, PlaceCardView.swift |
| 2 | SavedPlacesMapView full implementation | b54ec16 | TripTracker/Features/Map/SavedPlacesMapView.swift, TripTracker/App/TripTrackerApp.swift |

## Build & Test Results

| Check | Result |
|-------|--------|
| xcodebuild build | BUILD SUCCEEDED |
| FilterStateTests | TEST SUCCEEDED — all 5 tests pass |
| grep Annotation check | PASS: No Annotation usage in Features/Map/ |
| grep filterByViewport | FOUND in SavedPlacesMapView.swift (file-level free function) |
| grep MapPlaceListContent | FOUND in SavedPlacesMapView.swift (private struct) |
| grep DragGesture on Capsule only | PASS: DragGesture(minimumDistance: 4) attached to Capsule only |
| grep UnevenRoundedRectangle | FOUND in BottomSheetView.swift |
| grep ContentUnavailableView | PASS: Not present in SavedPlacesMapView.swift |
| grep presentationDetents | PASS: Not present in SavedPlacesMapView.swift |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 2 - Missing Critical Functionality] FilterState not injected at app root**
- **Found during:** Task 2 verification (test runner crash before establishing connection)
- **Issue:** `SavedPlacesMapView` uses `@Environment(FilterState.self)` but `TripTrackerApp` did not inject `FilterState` via `.environment()`. This caused the app to crash at runtime when the Map tab loaded, manifesting as a test runner "Early unexpected exit before establishing connection" failure.
- **Fix:** Added `@State private var filterState = FilterState()` to `TripTrackerApp` and `.environment(filterState)` to the `RootView()` call chain.
- **Files modified:** `TripTracker/App/TripTrackerApp.swift`
- **Commit:** b54ec16

## Known Stubs

None. All four view files are fully functional implementations. The FAB correctly presents `AddPlaceView` (which was already fully implemented in plan 02-04's commit `451d858`). No placeholder text or hardcoded empty values flow to the UI.

## Threat Flags

No new security-relevant surface beyond the plan's threat model:
- T-02-03-01 (MapKit tile requests to Apple servers) — accepted, no PII
- T-02-03-02 (Location permission) — no CLLocationUpdate in this plan; coordinates come from saved SwiftData records
- T-02-03-03 (#Predicate rawValue filter) — rawValues derive from enum.allCases closed set; no user string injection

## Self-Check: PASSED

- TripTracker/Features/Map/BottomSheetView.swift: FOUND
- TripTracker/Features/Map/FilterChipRow.swift: FOUND
- TripTracker/Features/Map/PlaceCardView.swift: FOUND
- TripTracker/Features/Map/SavedPlacesMapView.swift: FOUND (no ContentUnavailableView stub)
- TripTracker/App/TripTrackerApp.swift: MODIFIED (FilterState injected)
- Commit b54ec16: FOUND
- FilterStateTests: PASS
- Annotation check: PASS (0 results)
- Build: SUCCEEDED
