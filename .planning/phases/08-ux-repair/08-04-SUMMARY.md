---
phase: 08-ux-repair
plan: "04"
subsystem: UX / Planner / Map / Settings
tags: [ux-repair, navigation, map, planner, tdd, dark-mode, capture]
dependency_graph:
  requires: [08-01, 08-02]
  provides: [sync-banner-relocated, trip-type-bottom-sheet, multiday-selection-guard, poi-type-inference, must-include-filter, seed-feedback, dark-map-tiles]
  affects: [RootView, SyncStatusBanner, PlannerView, MultiDaySetupView, AddPlaceViewModel, AddPlaceConfirmView, PlaceLookupResult, SavedPlacesMapView, SettingsView]
tech_stack:
  added: []
  patterns:
    - "File-level free functions (shouldSearch, placeType, filterMustInclude) for testability via @testable import"
    - "poiCategoryRaw: String? = nil on PlaceLookupResult — captures non-Sendable MKPointOfInterestCategory as stable string at search time"
    - "@Environment(\.colorScheme) + .preferredColorScheme(colorScheme) on Map subtree to follow manual dark override"
    - "#if DEBUG state vars (isSeedRunning, seedResultMessage) inside DEBUG-gated section"
key_files:
  created: []
  modified:
    - TripTracker/App/RootView.swift
    - TripTracker/App/SyncStatusBanner.swift
    - TripTracker/Features/Planner/PlannerView.swift
    - TripTracker/Features/Planner/MultiDaySetupView.swift
    - TripTracker/Features/Capture/AddPlaceViewModel.swift
    - TripTracker/Features/Capture/AddPlaceConfirmView.swift
    - TripTracker/Services/PlaceLookupService.swift
    - TripTracker/Features/Map/SavedPlacesMapView.swift
    - TripTracker/Features/Settings/SettingsView.swift
    - TripTrackerTests/PlannerTests/MultiDaySelectionTests.swift
decisions:
  - "Used .preferredColorScheme(colorScheme) on Map subtree (not .mapStyle dark variant) — simpler and works with all map style variants including standard"
  - "poiCategoryRaw gets = nil default on PlaceLookupResult struct so existing call sites (PlaceSearchView, URLExtractionService) compile without changes"
  - "filterMustInclude operates on [String] (names) rather than [SavedPlace] to keep it pure and testable; sorted separately in the view using localizedCompare"
metrics:
  duration: "~35 minutes (continuation agent)"
  completed: "2026-07-05"
  tasks_completed: 3
  files_modified: 10
---

# Phase 8 Plan 04: UX Repair (Chrome, Dialog, Selection, Inference, Feedback) Summary

**One-liner:** Relocated sync banner off navigation chrome, guarded Multi-Day region selection loop with unit tests, added POI→PlaceType inference at save time, must-include filter with alpha sort, seed button feedback, and dark map tiles following manual theme override.

## Tasks Completed

| # | Task | Commit | Key files |
|---|------|--------|-----------|
| 1 | Relocate + theme + dismiss sync banner; trip-type bottom sheet | 5a3083c | RootView.swift, SyncStatusBanner.swift, PlannerView.swift |
| 2 RED | Failing tests for shouldSearch, POI→PlaceType, must-include filter | b646aa7 | MultiDaySelectionTests.swift |
| 2 GREEN | Implement helpers + guard + inference + filter/sort | c91af53 | MultiDaySetupView.swift, AddPlaceViewModel.swift, AddPlaceConfirmView.swift, PlaceLookupService.swift, MultiDaySelectionTests.swift |
| 3 | Seed button feedback (DEBUG) + dark map tiles | 79956f7 | SettingsView.swift, SavedPlacesMapView.swift |

## What Was Built

### Task 1 — Sync banner + trip-type bottom sheet (5a3083c)

- Moved `SyncStatusBanner` from a full-screen `.overlay(alignment: .top)` on the `TabView` to a `.safeAreaInset(edge: .top)` so it pushes content down rather than floating over navigation titles and back buttons.
- Themed the banner for dark mode using `theme.colors.backgroundSecondary` / `theme.colors.textPrimary` instead of the previous hard-coded surface opacity that read as white in dark mode.
- Added an "x" dismiss button; `.notSignedIn` / `.iCloudUnavailable` dismissal is session-persistent via a new `isDismissed` flag in `SyncStatusManager`; `.synced` keeps its 2s auto-dismiss.
- `PlannerView` trip-type chooser: replaced the `.confirmationDialog` anchored to the toolbar button (which presented as a top popover with no anchor) with a `.sheet` bottom sheet showing Day Trip / Multi-Day / Cancel — reliably bottom-anchored on iPhone.

### Task 2 — Multi-Day guard + POI inference + must-include filter (b646aa7 + c91af53)

TDD RED → GREEN cycle:

**RED (b646aa7):** 14 tests written for three pure helpers — all failing before implementation.

**GREEN (c91af53):**
- `shouldSearch(query:resolvedName:)` — file-level free function that returns `false` when `query == resolvedName` (selection write-back) and `true` when the user is actively typing. Wired into `MultiDaySetupView`'s `onChange` guard so `selectLocation` no longer re-triggers search.
- `placeType(forPOICategoryRaw:)` — maps `MKPointOfInterestCategory.rawValue` strings to `PlaceType` via exact-match switch + substring fallback. Covers park, hike, restaurant, lodging, viewpoint, activity. Default `.other`.
- `PlaceLookupResult.poiCategoryRaw: String? = nil` — captures the POI category string at `MKMapItem` resolution time (inside `AddPlaceViewModel.search` on `@MainActor`) before the non-Sendable `MKMapItem` is released. Existing call sites in `PlaceSearchView` and `URLExtractionService` compile unchanged thanks to the default `= nil`.
- `AddPlaceConfirmView.selectedType` now infers its initial value from `placeType(forPOICategoryRaw: result.poiCategoryRaw)` so saving Zion pre-selects `.park`.
- `filterMustInclude(names:query:)` — pure free function for case-insensitive substring filter. Wired to a `mustIncludeFilter` TextField in the must-include section; `displayPlaces` applies the filter then sorts alphabetically via `localizedCompare`, fixing the "1, 10, 100" seeded-name ordering.

All 14 `MultiDaySelectionTests` pass under `-only-testing:TripTrackerTests/MultiDaySelectionTests`.

### Task 3 — Seed feedback + dark map tiles (79956f7)

- `SettingsView` (DEBUG block): added `isSeedRunning` and `seedResultMessage` state (both `#if DEBUG`). Button shows a `ProgressView` spinner and "Seeding…" label while running, is disabled during the task, then shows "Seeded 500 places (N total)" inline after completion. N is the live `fetchCount` so it reflects any pre-existing rows.
- `SavedPlacesMapView`: reads `@Environment(\.colorScheme)` — which already reflects the `preferredColorScheme` applied at the `WindowGroup` level by `ThemeManager` — and applies `.preferredColorScheme(colorScheme)` to the `Map`. This causes the standard map style to render dark tiles when the app theme is Dark or Dusk while the system is in Light, which was the exact failure in the audit.

## Deviations from Plan

None — plan executed exactly as written. One auto-fix applied:

**[Rule 2 - Missing default] Added `= nil` default to `PlaceLookupResult.poiCategoryRaw`**
- **Found during:** Task 2 GREEN
- **Issue:** Swift's memberwise initializer requires all stored properties. `PlaceSearchView` and `URLExtractionService` both construct `PlaceLookupResult` without a POI category; they would fail to compile without the default.
- **Fix:** Changed `var poiCategoryRaw: String?` to `var poiCategoryRaw: String? = nil`.
- **Files modified:** `TripTracker/Services/PlaceLookupService.swift`
- **Commit:** c91af53

## TDD Gate Compliance

| Gate | Commit | Status |
|------|--------|--------|
| RED (test commit) | b646aa7 `test(08-04): add failing tests...` | PASS |
| GREEN (feat commit) | c91af53 `feat(08-04): GREEN — shouldSearch...` | PASS |
| REFACTOR | Not needed | N/A |

## Human Verify Notes

- **Banner:** should not cover large titles or back button on any tab; should be legible in dark mode (dark background, not white); "x" dismiss hides it for the session.
- **Trip-type chooser:** tapping "+" or "Plan a Trip" should slide a sheet up from the bottom with Day Trip / Multi-Day / Cancel.
- **Multi-Day selection:** picking a region from the suggestion list should close the list and keep it closed.
- **Zion pre-selects Park:** saving via search result whose POI category is `nationalPark` (or similar) should arrive at the confirm view with the Park chip pre-selected.
- **Must-include filter:** typing in the filter field narrows the 500-row list by name (case-insensitive); alphabetically sorted.
- **Seed feedback:** tapping "Seed 500 Test Places" greys out the button and shows a spinner, then shows "Seeded 500 places (N total)" inline.
- **Dark map tiles:** with system in Light mode and app theme set to Dark or Dusk, the Map tab should show dark tiles, not light.

## Known Stubs

None.

## Threat Flags

None. All changes are presentation-layer only with no new network endpoints, auth paths, or trust-boundary data flows. Seed feedback remains `#if DEBUG`-gated per T-08-04-03.

## Self-Check

Files exist:
- TripTracker/Features/Map/SavedPlacesMapView.swift — modified
- TripTracker/Features/Settings/SettingsView.swift — modified
- TripTracker/Features/Planner/MultiDaySetupView.swift — modified
- TripTracker/Services/PlaceLookupService.swift — modified
- TripTrackerTests/PlannerTests/MultiDaySelectionTests.swift — modified

Commits:
- 5a3083c (Task 1)
- b646aa7 (Task 2 RED)
- c91af53 (Task 2 GREEN)
- 79956f7 (Task 3)

## Self-Check: PASSED
