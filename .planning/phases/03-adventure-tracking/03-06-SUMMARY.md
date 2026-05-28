---
phase: 03-adventure-tracking
plan: "06"
subsystem: tracking-globe
tags: [mapkit, uiviewrepresentable, globe, overlays, annotations, observable, tracking]
dependency_graph:
  requires:
    - 03-04 (TrackingStats + computeStats)
    - 03-05 (NPSDataActor, GeoJSONLoader)
  provides:
    - TrackingMapView UIViewRepresentable globe (TRACK-03)
    - GlobeOverlayCoordinator MKMapViewDelegate with teal polygon rendering (TRACK-04)
    - TrackingViewModel @Observable coordinator with NPS fetch + GeoJSON load + annotations (TRACK-05)
    - ParkAnnotation MKPointAnnotation subclass with isVisited flag for pin tinting
  affects:
    - TripTracker/Features/Tracking/TrackingViewModel.swift (new file)
    - TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift (new file)
    - TripTracker/Features/Tracking/TrackingMapView.swift (new file)
tech_stack:
  added: []
  patterns:
    - "UIViewRepresentable wrapping MKMapView for globe rendering (no SwiftUI Map — delegate-level polygon renderers require UIKit)"
    - "MKHybridMapConfiguration(elevationStyle: .realistic) replaces deprecated mapType setter"
    - "Camera set once in makeUIView; never in updateUIView (Pitfall 1 mitigation)"
    - "MKPolygon + MKMultiPolygon both handled in rendererFor (Pitfall 2 mitigation)"
    - "Fixed teal #00C48C hardcoded in coordinator, not theme-linked (D-03)"
    - "MKMarkerAnnotationView with leaf.fill glyph for park pins (D-04)"
    - "@Observable @MainActor TrackingViewModel mirrors SyncStatusManager pattern"
    - "ParkAnnotation: MKPointAnnotation subclass with isVisited flag; nonisolated init for Swift 6 strict concurrency"
key_files:
  created:
    - TripTracker/Features/Tracking/TrackingViewModel.swift
    - TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift
    - TripTracker/Features/Tracking/TrackingMapView.swift
  modified: []
decisions:
  - "ParkAnnotation.init() must be nonisolated override — Swift 6 strict concurrency rejects MainActor-inferred init that overrides nonisolated MKPointAnnotation designated initializer"
  - "GlobeOverlayCoordinator comment references to deprecated APIs removed to keep grep acceptance-criteria clean (comments only, no functional change)"
  - "loadGeoJSON uses empty-guard shortcut (returns empty array when sets are empty) to avoid unnecessary GeoJSONLoader creation when user has no visited regions yet"
metrics:
  duration_seconds: 798
  completed_date: "2026-05-28"
  tasks_completed: 3
  files_changed: 3
---

# Phase 3 Plan 06: Globe Hero Layer (TrackingMapView + GlobeOverlayCoordinator + TrackingViewModel) Summary

Globe UIViewRepresentable with MKHybridMapConfiguration realistic elevation, fixed teal polygon fills for visited states/countries (Pitfall 2 multi-polygon safe), MKMarkerAnnotationView leaf.fill park pins tinted by visited state, and @Observable @MainActor TrackingViewModel coordinating NPS fetch, GeoJSON load, annotation building, and stats recompute.

## What Was Built

### Task 1: TrackingViewModel (commit b69818a)

Created `TripTracker/Features/Tracking/TrackingViewModel.swift`:

- `@Observable @MainActor final class TrackingViewModel` with `init() {}`
- `showAllParks: Bool = false` (D-05 default OFF)
- `fetchParksIfNeeded(container: ModelContainer) async`: reads `NPS_API_KEY` from `Bundle.main.object(forInfoDictionaryKey:)`, falls back to `"DEMO_KEY"`, constructs `NPSDataActor(modelContainer: container)`, catches all errors into `parksLoadError` (non-fatal per T-03-17)
- `loadGeoJSON(visitedRegions:visitedCountries:) async`: calls `GeoJSONLoader().loadVisitedOverlays` for `us-states-20m.geojson` and `countries-50m.geojson`; merges into `visitedPolygons`
- `buildParkAnnotations(from parks:)`: maps `NationalPark` models to `ParkAnnotation` objects, populates both `allParkAnnotations` and `visitedParkAnnotations`
- `recomputeStats(context:)`: calls `computeStats(context: context)` — for Pitfall 6 (stale stats)
- `final class ParkAnnotation: MKPointAnnotation, @unchecked Sendable` with `isVisited: Bool` and `nonisolated override init()` (Swift 6 fix)

**Deviation (Rule 1 - Bug):** `ParkAnnotation.init()` required `nonisolated override` — Swift 6 strict concurrency treats the enclosing `@MainActor` file as inferred isolation for `init()`, which conflicts with `MKPointAnnotation`'s nonisolated designated initializer. Fixed by adding `nonisolated override init() { super.init() }` before the build failure.

### Task 2: GlobeOverlayCoordinator (commit 7b0644a)

Created `TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift`:

- `final class GlobeOverlayCoordinator: NSObject, MKMapViewDelegate, @unchecked Sendable`
- `rendererFor overlay`: handles `MKPolygon` → `MKPolygonRenderer` AND `MKMultiPolygon` → `MKMultiPolygonRenderer` (Pitfall 2 — multi-part country boundaries like USA/France/Japan)
- Fixed teal: `UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)` fill, `alpha: 0.8` stroke, `lineWidth: 1.5` (D-03 — NOT from theme)
- `viewFor annotation`: returns `MKMarkerAnnotationView` with `UIImage(systemName: "leaf.fill")` glyph; `markerTintColor = parkAnnotation.isVisited ? accentColor : unvisitedColor` (D-04)
- `var accentColor: UIColor` mutable for theme updates from `updateUIView`

### Task 3: TrackingMapView (commit 9479f84)

Created `TripTracker/Features/Tracking/TrackingMapView.swift`:

- `struct TrackingMapView: UIViewRepresentable` returning `MKMapView`
- `makeUIView`: `MKHybridMapConfiguration(elevationStyle: .realistic)`, initial camera at 39°N 98°W from 15,000,000m altitude (US fully visible), `accessibilityLabel = "Adventure tracking map. Visited regions shown in teal."`
- `updateUIView`: swaps overlays (`removeOverlays` + `addOverlays(visitedPolygons)`), swaps annotations based on `showAllParks` toggle, updates `context.coordinator.accentColor` — NEVER calls `setCamera` (Pitfall 1 / T-03-19 mitigation)
- `makeCoordinator()`: returns `GlobeOverlayCoordinator(accentColor: accentColor)`
- No SwiftUI `Map` or declarative polygon types — UIKit-only

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] ParkAnnotation init Swift 6 isolation conflict**
- **Found during:** Task 1 build verification
- **Issue:** `final class ParkAnnotation: MKPointAnnotation` inherits `@MainActor` isolation from the `@Observable @MainActor` class in the same file. Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY = complete`) rejects this because `MKPointAnnotation`'s designated `init()` is nonisolated — overriding it with a `@MainActor` init is a concurrency violation.
- **Fix:** Added `nonisolated override init() { super.init() }` to `ParkAnnotation`
- **Files modified:** `TripTracker/Features/Tracking/TrackingViewModel.swift`
- **Commit:** b69818a (Task 1 commit, fix included in original)

**2. [Rule 1 - Bug] Comment references to deprecated API strings tripped grep acceptance criteria**
- **Found during:** Task 3 acceptance criteria verification
- **Issue:** Comments in `GlobeOverlayCoordinator.swift` and `TrackingMapView.swift` used the exact strings `Marker(`, `hybridFlyover`, and `MapPolygon` to document what NOT to use — causing the grep checks (which look for zero occurrences) to return false positives
- **Fix:** Rephrased comments to avoid exact pattern strings while preserving intent
- **Files modified:** `TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift`, `TripTracker/Features/Tracking/TrackingMapView.swift`
- **Commit:** 9479f84 (Task 3 commit, fix included in original)

## Known Stubs

None. All three files are fully implemented:
- `TrackingViewModel` wires to real `NPSDataActor` and `GeoJSONLoader` from 03-05
- `GlobeOverlayCoordinator` renders real polygon fills and real marker views
- `TrackingMapView` renders a real globe — `TrackingView` still uses a `ContentUnavailableView` placeholder (from 03-03), but that is addressed in 03-07 which wires TrackingMapView into TrackingView

## Threat Surface Scan

No new network endpoints, auth paths, or schema changes beyond what the plan's threat model covers.

- T-03-17 (mitigated): `fetchParksIfNeeded` catches into `parksLoadError`; globe renders with empty parks on failure
- T-03-18 (mitigated): Teal hardcoded as `196/255` in coordinator; `grep -c "196/255" GlobeOverlayCoordinator.swift` returns 5
- T-03-19 (mitigated): `setCamera` called only in `makeUIView`; `updateUIView` does not call `setCamera` — confirmed by absence in file
- T-03-20 (accepted): Park data is NPS public data cached in CloudKit private DB; no additional egress

## Self-Check: PASSED

Files created:
- TripTracker/Features/Tracking/TrackingViewModel.swift: FOUND
- TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift: FOUND
- TripTracker/Features/Tracking/TrackingMapView.swift: FOUND

Commits:
- b69818a feat(03-06): TrackingViewModel @Observable @MainActor coordinator — FOUND
- 7b0644a feat(03-06): GlobeOverlayCoordinator MKMapViewDelegate for globe polygons + park pins — FOUND
- 9479f84 feat(03-06): TrackingMapView UIViewRepresentable globe with MKHybridMapConfiguration — FOUND

Build: `xcodebuild build` → BUILD SUCCEEDED (confirmed, all three tasks)
