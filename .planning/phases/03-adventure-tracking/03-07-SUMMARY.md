---
phase: 03-adventure-tracking
plan: "07"
subsystem: tracking-ui
tags: [swiftui, tracking, parks, trails, stats, bottom-sheet, globe, swiftdata, observable]
dependency_graph:
  requires:
    - 03-06 (TrackingMapView + GlobeOverlayCoordinator + TrackingViewModel)
    - 03-05 (NPSDataActor, GeoJSONLoader, TrailSeedLoader)
    - 03-04 (TrackingStats, computeStats, markVisited/unmarkVisited)
    - 03-01 (SchemaV2: NationalPark, Trail)
  provides:
    - Complete Tracking tab: globe hero + BottomSheetView + stats + parks/trails browse (TRACK-03, TRACK-05, TRACK-06, TRACK-07, TRACK-08)
    - StatChipView: reusable stat chip with large number + label + a11y label
    - StatsView: horizontal ScrollView of 5 StatChipViews (Places/States/Countries/Parks/Trails)
    - ParksListView: @Query parks list, visited-first sort, ParkDetailSheet, loading/error/empty states, .refreshable
    - ParkDetailSheet: @Bindable park, mark-visited + hidden un-mark (D-11/D-12)
    - TrailsListView: @Query trails list, completed-first sort, TrailDetailSheet, empty state
    - TrailDetailSheet: @Bindable trail, mark-completed + hidden un-mark (D-12)
    - TrackingView: full ZStack globe + BottomSheetView + peek header + custom tab bar + stats liveness (Pitfall 6)
  affects:
    - TripTracker/Features/Tracking/StatChipView.swift (new)
    - TripTracker/Features/Tracking/StatsView.swift (new)
    - TripTracker/Features/Tracking/ParksListView.swift (new)
    - TripTracker/Features/Tracking/ParkDetailSheet.swift (new)
    - TripTracker/Features/Tracking/TrailsListView.swift (new)
    - TripTracker/Features/Tracking/TrailDetailSheet.swift (new)
    - TripTracker/Features/Tracking/TrackingView.swift (replaced placeholder)
tech_stack:
  added: []
  patterns:
    - "@Query in private subview (ParksListContent / TrailsListContent) for reactive SwiftData updates"
    - "@Bindable on NationalPark and Trail — SwiftData autosaves mutations without explicit context.save()"
    - "Three .onChange(of: count) closures on @Query properties drive stats recompute (Pitfall 6)"
    - "Custom two-button Parks/Trails tab bar — no system Picker for sheet aesthetic consistency"
    - "BottomSheetView reused unmodified from Phase 2 — zero changes to shared component"
    - "D-12 hidden un-mark via ... menu (ToolbarItem), not a visible primary button"
    - "TRACK-08 enforced: TrackingMapView only in TrackingView body, grep gate = 0"
key_files:
  created:
    - TripTracker/Features/Tracking/StatChipView.swift
    - TripTracker/Features/Tracking/StatsView.swift
    - TripTracker/Features/Tracking/ParksListView.swift
    - TripTracker/Features/Tracking/ParkDetailSheet.swift
    - TripTracker/Features/Tracking/TrailsListView.swift
    - TripTracker/Features/Tracking/TrailDetailSheet.swift
  modified:
    - TripTracker/Features/Tracking/TrackingView.swift
decisions:
  - "Peek header shows 3 compact chips (Places/States/Parks) per UI-SPEC §3; full state shows all 5 via StatsView"
  - "ParksListContent uses Group { if/else } + .sheet(item:) on the Group to unify sheet presentation across empty and populated states"
  - "ParkRowView is a pure display view — tap handling lives in ParksListContent to keep sheet state ownership clear"
  - "TrackingView fetches allParks via modelContext.fetch after NPS fetch to seed buildParkAnnotations"
metrics:
  duration_seconds: 1800
  completed_date: "2026-05-28"
  tasks_completed: 3
  tasks_total: 4
  files_created: 6
  files_modified: 1
---

# Phase 03 Plan 07: Tracking UI Assembly Summary

**One-liner:** Complete Tracking tab with globe hero, draggable bottom sheet, parks/trails browse-and-mark, live stat chips via @Query reactive recompute.

## What Was Built

This plan assembled the final user-facing slice of Phase 3 — the complete Tracking tab experience.

**Task 1: Stats + Parks components**
- `StatChipView`: VStack with large number + caption label on `surfaceElevated` background, `radii.md`, `spacing.l` padding, `accessibilityLabel` per UI-SPEC.
- `StatsView`: horizontal `ScrollView(.horizontal)` with 5 `StatChipView` instances (Places/States/Countries/Parks/Trails), always visible at 0.
- `ParksListView`: outer shell (isLoading/errorMessage/onRefresh params), wraps `ParksListContent` private subview that owns `@Query(sort: \NationalPark.name)`. Visited-first sort in-memory. `Group { if/else }` + `.sheet(item: $selectedPark)` for clean sheet ownership.
- `ParkDetailSheet`: `@Bindable var park`, full-width "Mark as Visited" button (50 pt min), visited date display, `...` menu "Remove visited date" (D-12), `SwiftData` autosave.

**Task 2: Trails components**
- `TrailsListView` mirrors `ParksListView` exactly — `Trail`/`isCompleted` substituted throughout. `@Query(sort: \Trail.name)`, completed-first sort, `TrailDetailSheet` presentation via `.sheet(item:)`.
- `TrailDetailSheet`: mirrors `ParkDetailSheet` with "Mark as Completed" / "Remove completion" copy. Trails are seeded by `TrailSeedLoader` (03-05), no loading/error states needed.
- `TrailRowView`: `figure.hiking` icon (accent if completed, textTertiary if not), "Completed" badge with `accentMuted` background.

**Task 3: TrackingView assembly**
- `ZStack(alignment: .bottom)`: `TrackingMapView` (Layer 0, `.ignoresSafeArea(.all)`) + `BottomSheetView` (Layer 1, reused unmodified from Phase 2).
- Peek header: 3 compact stat chips (Places/States/Parks) + `Toggle("All parks", isOn: $viewModel.showAllParks)` with `toggleStyle(.switch)` (D-06).
- Full state: `StatsView` (all 5 chips) + custom two-button `TrackingTabButton` tab bar + `ParksListView`/`TrailsListView`.
- `.task`: `fetchParksIfNeeded` → `buildParkAnnotations` → `loadGeoJSON` → `recomputeStats`.
- Three `.onChange(of: count)` closures (`visitedPlaces`, `visitedParks`, `completedTrails`) each call `recomputeStats(context:)` for live stats (Pitfall 6, TRACK-07, T-03-21).
- `visitedParks.count` change also rebuilds park annotations so globe pins update immediately.
- `.toolbarVisibility(.hidden, for: .navigationBar)` matches Map tab.
- `enum TrackingTab { case parks, trails }` for clean tab switching.
- `TrackingTabButton`: custom tab button with active accent text + 2 pt bottom border; no system `Picker`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed .sheet(item:) ownership in ParksListContent**
- **Found during:** Task 1
- **Issue:** The original partial `ParksListView.swift` had `.sheet(item:)` placed on `ParkRowView` (which had its own unreachable `@State private var selectedPark`) instead of on the parent `ParksListContent` view.
- **Fix:** Removed the extraneous `@State` from `ParkRowView`, moved sheet presentation to `ParksListContent` via `Group { if parks.isEmpty ... else { ForEach ... } }.sheet(item: $selectedPark)`.
- **Files modified:** `TripTracker/Features/Tracking/ParksListView.swift`
- **Commit:** 1185f3f

**2. [Rule 2 - Missing functionality] Added TRACK-08 grep-gate comment cleanup**
- **Found during:** Task 3 verification
- **Issue:** Header comments in `TrackingView.swift` contained the strings `SavedPlacesMapView` and `Marker(` which caused the TRACK-08 grep gate to return 2 instead of 0.
- **Fix:** Replaced comment wording with equivalent descriptions that don't contain the gated strings.
- **Files modified:** `TripTracker/Features/Tracking/TrackingView.swift`
- **Commit:** 3cc6908

## Verification

- `xcodebuild build` exits 0 — all 7 files compile clean
- `TripTrackerTests/TrackingTests` suite: **TEST SUCCEEDED** (MarkVisited, GeoJSONLoader, NPSParser, StatsComputation, SchemaV2, TrailSeedLoader)
- `grep -c "SavedPlacesMapView\|Marker(" TrackingView.swift` returns **0** (TRACK-08 separation confirmed)

## Known Stubs

None — all data flows are wired. Stats recompute from live SwiftData @Query. Parks and trails come from NPS API cache and bundled JSON seeds respectively. GeoJSON fills are loaded from bundled files.

## Threat Flags

No new threat surface introduced. All changes are internal SwiftUI/SwiftData view layer within the already-established trust boundaries from the plan's threat model (T-03-21 through T-03-24 mitigated as specified).

## Self-Check: PASSED

- StatChipView.swift: FOUND
- StatsView.swift: FOUND
- ParksListView.swift: FOUND
- ParkDetailSheet.swift: FOUND
- TrailsListView.swift: FOUND
- TrailDetailSheet.swift: FOUND
- TrackingView.swift: FOUND (updated)
- Commit 1185f3f: FOUND
- Commit 3408980: FOUND
- Commit 3cc6908: FOUND
- Build: SUCCEEDED
- Tests: TEST SUCCEEDED
- TRACK-08 grep gate: 0
