---
phase: 09-region-experience-premium-polish
plan: "03"
subsystem: map-cluster-density
tags: [tdd, green, clustering, map-ui, annotation, marker, density-signal]
dependency_graph:
  requires:
    - PlaceCluster struct + computeClusters RED stub (09-01)
    - RegionChipRail + camera jump + filter pill in SavedPlacesMapView (09-02)
  provides:
    - computeClusters GREEN (ClusterBubbleTests 3/3 pass)
    - ClusterAnnotationView themed count bubble component
    - SavedPlacesMapView: zoom-threshold Marker/Annotation branch wired
    - Cluster tap-to-zoom into boundingRegion (D-06)
    - D-07 recompute debounced off existing onMapCameraChange(.onEnd)
  affects:
    - TripTracker/Core/MapClusterEngine.swift (stub → GREEN)
    - TripTracker/Features/Map/ClusterAnnotationView.swift (new)
    - TripTracker/Features/Map/SavedPlacesMapView.swift (cluster branch wired)
tech_stack:
  added: []
  patterns:
    - Grid-based geographic clustering (gridSize×gridSize cells, centroid per cell)
    - Mutually-exclusive Map content branch (cluster Annotations vs Marker pins)
    - Debounced cluster recompute via onMapCameraChange(.onEnd) — D-07
    - PlaceCluster.Identifiable via composite lat/lon string id
    - reduceMotion-guarded withAnimation for cluster tap zoom (D-06)
key_files:
  created:
    - TripTracker/Features/Map/ClusterAnnotationView.swift
  modified:
    - TripTracker/Core/MapClusterEngine.swift
    - TripTracker/Features/Map/SavedPlacesMapView.swift
decisions:
  - "computeClusters excludes singletons (count == 1) — they stay as individual Marker pins, preserving pin density signal for single saves"
  - "PlaceCluster is Identifiable via composite lat/lon string — stable within a single camera-change cycle, no UUID required"
  - "Cluster Annotation is the only permitted Annotation in SavedPlacesMapView (D-05); grep -c Annotation( == 1 enforced"
  - "zoomIntoCluster uses withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) per UI-SPEC a11y contract"
  - "clusters cleared to [] below clusterZoomThreshold to avoid holding stale state at fine zoom"
  - "Secrets.xcconfig copied from main repo to worktree — required for worktree xcodebuild; not committed (gitignored)"
metrics:
  duration_seconds: 2700
  completed_date: "2026-07-06T20:00:00Z"
  tasks_completed: 2
  files_changed: 3
---

# Phase 09 Plan 03: Map Cluster Density Summary

**One-liner:** GREEN grid-based computeClusters + themed ClusterAnnotationView bubble + mutually-exclusive zoom-threshold branch wired into SavedPlacesMapView — the map now communicates density at country/state zoom instead of silently hiding pins.

## What Was Built

### Task 1: GREEN computeClusters + ClusterAnnotationView (commit 6b8ffeb)

**MapClusterEngine.swift** (modified)
- Replaced RED `computeClusters` stub with real grid engine:
  - Divides visible region into `gridSize × gridSize` cells (default 5×5)
  - Guards: returns [] for gridSize <= 0, zero span, or zero cell dimensions
  - Places are filtered to those inside the region bounding box (center ± span/2)
  - Each place is assigned to a cell via `floor((coord - minBound) / cellSize)`
  - Cells with `count > 1` become `PlaceCluster`; singletons excluded (stay as Marker pins)
  - Centroid is mean lat/lon of all member coordinates
  - `boundingRegion` spans member min/max lat/lon with a 0.02° span floor for near-collocated clusters
- `PlaceCluster` now conforms to `Identifiable` via a composite `"%.6f,%.6f"` string id
- Private `clusterFromMembers(_:)` helper — mirrors `haversineMeters` convention from ClusterEngine.swift

**ClusterAnnotationView.swift** (new, `TripTracker/Features/Map/`)
- `struct ClusterAnnotationView: View` — `let count: Int`, `let onTap: () -> Void`, `@Environment(\.theme)`
- Body: `Button(action: onTap)` wrapping a `ZStack` with a `Circle().fill(theme.colors.surface)` + `.overlay(Circle().strokeBorder(theme.colors.accentMuted, lineWidth: 2))`
- Count label: `Text("\(count)")` in `theme.typography.caption`, `theme.colors.textSecondary`
- Min diameter 36pt; grows by 4pt per additional 10 places above 9
- `.buttonStyle(.plain)`, `.contentShape(Circle())` for circular hit target
- `.accessibilityLabel("\(count) places in this area. Double tap to zoom in.")`
- Zero hard-coded colors/fonts — all theme tokens

**Test results:**
- ClusterBubbleTests: 3/3 PASS (GREEN)
  - `computeClustersReturnsSingleClusterForNearbyPair` PASS
  - `clusterCountEqualsNumberOfMemberPlaces` PASS
  - `clusterCenterIsWithinBoundingRegion` PASS

### Task 2: Wire zoom-threshold branch into SavedPlacesMapView (commit 793d521)

**SavedPlacesMapView.swift** (modified)
- Added `@State private var clusters: [PlaceCluster] = []`
- Added `private let clusterZoomThreshold: CLLocationDegrees = 10.0` (D-04/D-05)
- Added `private func zoomIntoCluster(_ cluster: PlaceCluster)` — animates `cameraPosition = .region(cluster.boundingRegion)` guarded by `reduceMotion ? nil : .easeInOut(duration: 0.25)` (D-06)
- Map content body replaced with mutually-exclusive branch (D-04/D-05):
  - Wide zoom (`latitudeDelta > 10.0` AND `!clusters.isEmpty`): `ForEach(clusters) { cluster in Annotation("", coordinate: cluster.center) { ClusterAnnotationView(count: cluster.count) { zoomIntoCluster(cluster) } } }` — the ONLY sanctioned `Annotation` in this file (D-05)
  - Close zoom: original `ForEach(allPlaces...) { Marker(...) }` unchanged
- Existing `.onMapCameraChange(frequency: .onEnd)` extended (still exactly ONE closure — D-07):
  - Above threshold: `clusters = computeClusters(allPlaces, in: context.region)`
  - Below threshold: `clusters = []` to avoid stale cluster state at fine zoom
- 09-02 RegionChipRail overlay, RegionFilterPill, and `onChange(of: filterState.regionFilter)` camera jump all preserved unchanged

**Verification:**
- `grep -c "Annotation(" SavedPlacesMapView.swift` = 1 (cluster-only D-05 invariant)
- `grep -c "onMapCameraChange" SavedPlacesMapView.swift` = 1 (single closure D-07)
- `grep -q "RegionChipRail" SavedPlacesMapView.swift` = true (09-02 preserved)
- BUILD SUCCEEDED

## Deviations from Plan

**1. [Rule 3 - Blocking] Secrets.xcconfig missing from worktree**
- **Found during:** Task 1 test run (xcodebuild failed with `Unable to open base configuration reference file`)
- **Issue:** The worktree does not inherit the gitignored `Secrets.xcconfig` from the main checkout
- **Fix:** Copied `Secrets.xcconfig` from main repo to worktree; file is gitignored, not committed
- **Impact:** None on behavior; required for worktree xcodebuild to succeed

## TDD Gate Compliance

- RED gate: `test(09-01)` commits at Wave 1 (commits `78b8cf1`, `cdec5a9`) — landed before this wave.
- GREEN gate: `feat(09-03)` commit at `6b8ffeb` — computeClusters real implementation. ClusterBubbleTests 3/3 PASS confirmed.
- REFACTOR gate: Not required; code is clean on initial pass.

## Known Stubs

None added in this plan. Remaining stubs from prior plans (tracked in 09-02-SUMMARY) are unchanged:

| Stub | File | When GREEN |
|------|------|------------|
| `placeMatchesSearch(_:query:)` | CanonicalRegion.swift | 09-04 |
| `groupSectionTitle(for:)` | CanonicalRegion.swift | 09-04 |
| `isMilestoneNewState(place:codesBefore:)` | CanonicalRegion.swift | 09-05 |

## Threat Flags

No new network endpoints, auth paths, file access, or egress surfaces introduced. Cluster geometry is computed in-memory from user-owned coordinates, rendered on-device only (T-09-04: accepted). T-09-05 (per-frame cluster compute) mitigated — single `onMapCameraChange(.onEnd)` closure confirmed by acceptance check. No packages added (T-09-SC: mitigated).

## Self-Check: PASSED

Files verified present:
- TripTracker/Core/MapClusterEngine.swift FOUND
- TripTracker/Features/Map/ClusterAnnotationView.swift FOUND
- TripTracker/Features/Map/SavedPlacesMapView.swift FOUND

Commits verified:
- 6b8ffeb feat(09-03): GREEN computeClusters grid engine + ClusterAnnotationView bubble FOUND
- 793d521 feat(09-03): wire zoom-threshold Marker/cluster branch + recompute + tap-to-zoom FOUND

ClusterBubbleTests: 3/3 GREEN. BUILD SUCCEEDED.
