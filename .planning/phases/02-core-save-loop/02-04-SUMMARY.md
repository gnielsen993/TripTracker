---
phase: 02-core-save-loop
plan: "04"
subsystem: Capture / Add Place Flow
tags: [swiftui, mklocalSearch, cllocationupdate, swiftdata, duplicate-detection]
dependency_graph:
  requires:
    - 02-02  # AddPlaceViewModel, PlaceLookupResult
  provides:
    - AddPlaceView (sheet container)
    - PlaceSearchView (MKLocalSearch + GPS capture)
    - AddPlaceConfirmView (name, type, inline duplicate warning, save)
  affects:
    - SavedPlacesMapView (sheet is already wired via isAddingPlace)
tech_stack:
  added: []
  patterns:
    - "@Observable + @Bindable for view-to-viewmodel binding"
    - "CLLocationUpdate.liveUpdates() one-shot GPS (whenInUse, break on first fix)"
    - "Inline duplicate warning as SwiftUI VStack inside List Section (not Alert)"
    - "NavigationStack search→confirm step navigation via @State selectedResult"
key_files:
  created:
    - TripTracker/Features/Capture/AddPlaceView.swift
    - TripTracker/Features/Capture/PlaceSearchView.swift
    - TripTracker/Features/Capture/AddPlaceConfirmView.swift
  modified: []
decisions:
  - "D-14 honored: no .presentationDetents on AddPlaceView; sheet height is system-default"
  - "D-13 honored: .sheet() presentation confirmed; no fullScreenCover"
  - "D-15 honored: custom TypeConfirmChip private struct for type picker, not Picker()"
  - "SETT-05 honored: CLLocationUpdate.liveUpdates() only; CLLocationManager never referenced in code"
  - "Duplicate warning inline (not Alert) per CONTEXT.md constraint"
  - "V5 input validation: name.count <= 200 guard in performSave"
  - "View existing stub left with TODO comment; PlaceDetailView wired in Wave 4"
metrics:
  duration: "~76 seconds"
  completed: "2026-05-25"
  tasks_completed: 2
  files_created: 3
  files_modified: 0
---

# Phase 02 Plan 04: Add Place Flow Summary

**One-liner:** Two-step search→confirm sheet with MKLocalSearch, CLLocationUpdate GPS, and inline 500m duplicate detection using AddPlaceViewModel from Wave 1.

## Tasks Completed

| # | Task | Commit | Files |
|---|------|--------|-------|
| 1 | PlaceSearchView + AddPlaceView | 8651c34 | AddPlaceView.swift, PlaceSearchView.swift |
| 2 | AddPlaceConfirmView | 8651c34 | AddPlaceConfirmView.swift |

## Build Result

`** BUILD SUCCEEDED **` — iOS Simulator (iPhone 17 Pro, OS 26.2). No errors.

## Compliance Checks

| Check | Result |
|-------|--------|
| No `presentationDetents` in code | PASS (only in comments) |
| No `CLLocationManager` in code | PASS (only in comments) |
| No `Alert(` for duplicate warning | PASS — inline SwiftUI VStack |
| `name.count <= 200` V5 validation | PASS |
| No `NSLocationAlwaysAndWhenInUseUsageDescription` | PASS |
| No `fullScreenCover` | PASS |

## Files Created

### AddPlaceView.swift
Sheet container with NavigationStack. Switches between PlaceSearchView and AddPlaceConfirmView based on `@State selectedResult: PlaceLookupResult?`. ViewModel constructed via `.task { viewModel = AddPlaceViewModel(context: modelContext) }` pattern. No `.presentationDetents` (D-14).

### PlaceSearchView.swift
MKLocalSearch results list driven by `viewModel.search(query:)` via `onChange` on `searchText`. "Use Current Location" always-first row uses `CLLocationUpdate.liveUpdates()` — breaks on first fix, triggers `NSLocationWhenInUseUsageDescription` automatically (SETT-05). Results display name + locality/region. Loading overlay while `viewModel.isSearching`. Empty state message when no results found.

### AddPlaceConfirmView.swift
Name `TextField` pre-filled from `result.name`. Custom `TypeConfirmChip` horizontal scrolling chip row for all `PlaceType.allCases` (D-15). Inline `@Query allPlaces` for duplicate detection via `viewModel.checkForDuplicate(coordinate:in:)`. Duplicate warning shows as themed SwiftUI `VStack` in a `List Section` with warning color border — not a system `Alert`. Save button disabled on empty name; `performSave` guards `name.count <= 200` (T-02-04-01 / ASVS L1 V5). "View existing" stub has TODO for Wave 4 wiring.

## Deviations from Plan

None — plan executed exactly as written. The grep compliance checks initially appeared to fail on CLLocationManager and presentationDetents, but both matches were in comment lines only; code-only grep confirmed full compliance.

## Known Stubs

| Stub | File | Reason |
|------|------|--------|
| "View existing" button in duplicate warning | AddPlaceConfirmView.swift | PlaceDetailView does not exist yet; wired in Wave 4 (Plan 05) |

## Self-Check: PASSED

- AddPlaceView.swift: FOUND
- PlaceSearchView.swift: FOUND
- AddPlaceConfirmView.swift: FOUND
- Commit 8651c34: confirmed via `git log --oneline`
