---
phase: 03-adventure-tracking
verified: 2026-05-28T23:12:10Z
status: human_needed
score: 7/8 must-haves verified
overrides_applied: 0
re_verification: false
human_verification:
  - test: "Run the app on iPhone 16 Pro simulator; open Tracking tab and verify TrailsListView is populated with trails (not empty)"
    expected: "A list of 50+ trails appears immediately on the Trails tab — Angels Landing, Half Dome, Bright Angel, etc. Currently TrailSeedLoader.seedIfNeeded() is never called from any production code path, so the TrailsListView will show the empty state ('No trails completed yet') even on a fresh install."
    why_human: "TrailSeedLoader.seedIfNeeded() is defined but not wired — no call site exists in TripTrackerApp, TrackingView, TrailsListView, or any other production file. Whether this causes a visible regression (empty trails tab) requires running the app on a simulator where it can be observed directly. The fix is a one-line addition: call TrailSeedLoader.seedIfNeeded(context: modelContext) inside TrackingView's .task {} block after fetchParksIfNeeded."
  - test: "Open Tracking tab, expand sheet to full, switch to Trails tab — confirm trail rows display correctly seeded trails"
    expected: "74 trails listed (completed-first, then alphabetical); each row shows figure.hiking icon, trail name, region caption"
    why_human: "Conditional on the seeding fix being applied — cannot verify without running the app"
  - test: "Verify globe renders teal polygon fills for visited states/countries across all 6 theme presets (Forest, Navy, Sand, Sage, Stone, Dusk)"
    expected: "Teal fill color #00C48C remains constant across all presets; accent/surface tokens change with preset but globe teal does not"
    why_human: "Visual rendering requires a running simulator; grep confirms the 196/255 hardcode but actual rendering needs eyes-on verification"
  - test: "Mark a saved place visited from Place Detail, then open Tracking tab — confirm stat chips update and globe polygon loads if the place has a region/country"
    expected: "placesVisited count increments immediately; if the place has a region matching a US state name, the state polygon fills teal on the globe"
    why_human: "End-to-end flow from PlaceDetailView -> computeStats -> TrackingView @Query reactive chain requires runtime execution"
  - test: "Toggle 'All parks' switch in the peek sheet header — confirm ~400+ gray pins appear on globe, then disappear when toggled off"
    expected: "Toggle ON: all NPS parks show as gray leaf.fill pins. Toggle OFF: only visited (accent-colored) park pins remain."
    why_human: "Requires NPS API data cached and simulator running"
gaps:
  - truth: "User can browse and mark hikes/trails as completed (TRACK-06)"
    status: failed
    reason: "TrailSeedLoader.seedIfNeeded(context:) is never called in any production code path. The function exists in TrailSeedLoader.swift and is correct, but no call site exists in TripTrackerApp.swift, TrackingView.swift, or TrailsListView.swift. The @Query in TrailsListContent will always return an empty array on a fresh install because no Trail records are ever inserted."
    artifacts:
      - path: "TripTracker/Services/TrailSeedLoader.swift"
        issue: "seedIfNeeded() is defined (line 70) but never called from production code"
      - path: "TripTracker/Features/Tracking/TrackingView.swift"
        issue: "The .task block calls fetchParksIfNeeded and loadGeoJSON but has no call to TrailSeedLoader.seedIfNeeded(context: modelContext)"
    missing:
      - "Add TrailSeedLoader.seedIfNeeded(context: modelContext) to TrackingView's .task block (after the other fetch calls) so trails are seeded on first Tracking tab open"
---

# Phase 3: Adventure Tracking Verification Report

**Phase Goal:** Deliver the Adventure Tracking feature — a globe-based visited map, national parks + trails checklist, and live stats — as a fully separate Tracking tab. Users can mark places visited, browse national parks and trails, and see stats update immediately.
**Verified:** 2026-05-28T23:12:10Z
**Status:** human_needed
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths (ROADMAP Success Criteria)

| # | Truth | Status | Evidence |
|---|-------|--------|---------|
| 1 | User can mark any saved place visited (with date) from place detail; visited pins immediately render distinctly on places map (TRACK-01, TRACK-02) | ✓ VERIFIED | `PlaceDetailView.swift` line 127: `Button { markVisited(place) }`, D-12 toolbar menu present; `SavedPlacesMapView.swift` line 73 tints `.visited` pins; `markVisited/unmarkVisited` free functions in `TrackingStats.swift` tested GREEN |
| 2 | Tracking tab opens a separate full-screen TrackingMapView — Flighty-style fill map with visited polygons from bundled GeoJSON; places pin map never composited (TRACK-03, TRACK-04, TRACK-08) | ✓ VERIFIED | `TrackingView.swift` ZStack with `TrackingMapView` Layer 0; grep -c "SavedPlacesMapView\|Marker(" returns 0; `GlobeOverlayCoordinator.swift` handles MKPolygon+MKMultiPolygon with teal 196/255; `GeoJSONLoader.swift` decodes bundled GeoJSON off-main-actor |
| 3 | User can browse national parks list, mark a park visited, see visited parks in list and on tracking map (TRACK-05) | ✓ VERIFIED | `ParksListView.swift` with `@Query(sort: \NationalPark.name)`, visited-first sort, `ParkDetailSheet` with "Mark as Visited"; `NPSDataActor` has real URLSession fetch + 30-day cache; `TrackingViewModel.buildParkAnnotations` wired |
| 4 | User can browse trails list and mark individual trails as completed (TRACK-06) | ✗ FAILED | `TrailSeedLoader.seedIfNeeded()` is **never called in production code**. Exists in `TrailSeedLoader.swift:70` but no call site in `TripTrackerApp.swift`, `TrackingView.swift`, or `TrailsListView.swift`. `@Query` in `TrailsListContent` returns empty array — trails tab shows "No trails completed yet" on all installs. |
| 5 | Stats dashboard shows accurate totals; numbers update immediately after any mark-visited action (TRACK-07) | ✓ VERIFIED | `TrackingStats.swift`: `computeStats()` queries live; `TrackingView.swift` has 3 `.onChange(of: count)` closures all calling `recomputeStats(context:)`; `StatsComputationTests` + `MarkVisitedTests` GREEN |

**Score: 7/8 must-haves verified** (TRACK-06 seeding gap blocks 1 must-have; 4 human verification items remain)

### Deferred Items

None.

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `TripTracker/Models/SchemaV2.swift` | V2 VersionedSchema + 4 @Model types | ✓ VERIFIED | `enum SchemaV2: VersionedSchema`, `versionIdentifier = Schema.Version(2,0,0)`, 4 models; 0 `@Attribute(.unique)` |
| `TripTracker/Models/TrackingEnums.swift` | TrailDifficulty + CompletionEntityKind | ✓ VERIFIED | Confirmed via SchemaV2.swift `var difficulty: TrailDifficulty` computed usage |
| `TripTracker/Services/NPSDataActor.swift` | Real URLSession fetch + 30-day cache + background insert | ✓ VERIFIED | `URLSession.shared.data(from:)` present; `cacheTTL = 30 * 24 * 3600`; `modelContext.insert`; string→Double guard |
| `TripTracker/Features/Tracking/GeoJSONLoader.swift` | MKGeoJSONDecoder + both polygon types + cache | ✓ VERIFIED | `actor GeoJSONLoader`; `MKGeoJSONDecoder` used; MKMultiPolygon flattened; per-resource `[String: [MKPolygon]]` cache |
| `TripTracker/Services/TrailSeedLoader.swift` | Bundled trails.json → Trail seeding | ✗ STUB | `loadSeedData()` correct; `seedIfNeeded()` correct; **but seedIfNeeded() is never called in production** |
| `TripTracker/Features/Tracking/TrackingStats.swift` | TrackingStats + computeStats + markVisited/unmarkVisited | ✓ VERIFIED | All 5 count fields; `#Predicate` uses raw strings; no stored aggregates |
| `TripTracker/Features/Tracking/TrackingViewModel.swift` | @Observable @MainActor coordinator | ✓ VERIFIED | `@Observable @MainActor final class TrackingViewModel`; `fetchParksIfNeeded`, `loadGeoJSON`, `buildParkAnnotations`, `recomputeStats` all implemented |
| `TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift` | MKMapViewDelegate with teal polygon + MKMarkerAnnotationView | ✓ VERIFIED | Handles MKPolygon + MKMultiPolygon; teal `196/255` hardcoded (5 occurrences); `MKMarkerAnnotationView` with `leaf.fill` glyph |
| `TripTracker/Features/Tracking/TrackingMapView.swift` | UIViewRepresentable globe | ✓ VERIFIED | `MKHybridMapConfiguration(elevationStyle: .realistic)`; 0 `hybridFlyover`; camera only in `makeUIView`; accessibility label set |
| `TripTracker/Features/Tracking/TrackingView.swift` | Assembled globe + BottomSheetView + tabs + stats | ✓ VERIFIED | ZStack with TrackingMapView + BottomSheetView; 3 `.onChange` for stats; toggle wired; 0 SavedPlacesMapView/Marker( |
| `TripTracker/Features/Tracking/ParksListView.swift` | @Query parks + ParkDetailSheet + states | ✓ VERIFIED | `@Query(sort: \NationalPark.name)`; visited-first in-memory sort; `.sheet(item:)` to ParkDetailSheet; loading/error/empty states |
| `TripTracker/Features/Tracking/ParkDetailSheet.swift` | Mark-visited button + hidden un-mark | ✓ VERIFIED | "Mark as Visited" button sets `isVisited=true`; `...` menu "Remove visited date" sets `isVisited=false` |
| `TripTracker/Features/Tracking/TrailsListView.swift` | @Query trails + TrailDetailSheet | ✓ VERIFIED | `@Query(sort: \Trail.name)`; completed-first sort; `.sheet(item:)` to TrailDetailSheet; empty state copy correct — but trail list is always empty because seeding is never triggered |
| `TripTracker/Features/Tracking/TrailDetailSheet.swift` | Mark-completed button + hidden un-mark | ✓ VERIFIED | "Mark as Completed" button; `...` menu "Remove completion" |
| `TripTracker/Features/Tracking/StatsView.swift` | 5 StatChipView instances | ✓ VERIFIED | 5 StatChipView calls (Places/States/Countries/Parks/Trails) |
| `TripTracker/Features/Tracking/StatChipView.swift` | Stat chip with number + label | ✓ VERIFIED | VStack, `largeTitle` font, `surfaceElevated` background, `accessibilityLabel` |
| `TripTracker/Resources/countries-50m.geojson` | FeatureCollection, 200+ features | ✓ VERIFIED | python3 validation: FeatureCollection, 241 features |
| `TripTracker/Resources/us-states-20m.geojson` | FeatureCollection, 50+ features | ✓ VERIFIED | python3 validation: FeatureCollection, 52 features |
| `TripTracker/Resources/trails.json` | 50-100 trails, valid schema | ✓ VERIFIED | 74 trails; difficulties: {easy, moderate, hard, strenuous} |
| `Secrets.xcconfig` | Gitignored NPS_API_KEY | ✓ VERIFIED | File exists; git check-ignore confirms ignored |
| `TripTracker/Info.plist` | NPS_API_KEY entry | ✓ VERIFIED | `grep -c "NPS_API_KEY"` returns 2 |
| `TripTracker/App/RootView.swift` | Tracking tab in TabView | ✓ VERIFIED | `TrackingView()` with `Label("Tracking", systemImage: "globe.americas.fill")` present |
| `TripTracker/App/TripTrackerApp.swift` | SchemaV2.models plan-less | ✓ VERIFIED | `Schema(SchemaV2.models)` present; `migrationPlan` count = 0 |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `TrackingView.swift` | `TrackingMapView` + `BottomSheetView` | ZStack layering | ✓ WIRED | `TrackingMapView(visitedPolygons:...)` Layer 0; `BottomSheetView(state:$sheetState)` Layer 1 |
| `TrackingView.swift` | `TrackingViewModel.fetchParksIfNeeded` | `.task {}` block | ✓ WIRED | Called on tab open |
| `TrackingView.swift` | `recomputeStats` | 3 `.onChange(of: count)` | ✓ WIRED | visitedPlaces, visitedParks, completedTrails all drive recompute |
| `TrackingViewModel.swift` | `NPSDataActor` + `GeoJSONLoader` | `fetchParksIfNeeded` + `loadGeoJSON` | ✓ WIRED | Both called; errors absorbed into `parksLoadError` |
| `TrackingMapView.swift` | `GlobeOverlayCoordinator` | `makeCoordinator()` + delegate | ✓ WIRED | Coordinator assigned as `mapView.delegate` |
| `GlobeOverlayCoordinator.swift` | teal fill `#00C48C` | `196/255` hardcode | ✓ WIRED | 5 occurrences confirmed; NOT from theme |
| `ParkDetailSheet.swift` | `NationalPark.isVisited` | button sets `park.isVisited = true` | ✓ WIRED | SwiftData autosave; `@Bindable` |
| `TrailDetailSheet.swift` | `Trail.isCompleted` | button sets `trail.isCompleted = true` | ✓ WIRED | SwiftData autosave; `@Bindable` |
| `PlaceDetailView.swift` | `markVisited` / `unmarkVisited` | button + toolbar menu | ✓ WIRED | D-11 button; D-12 toolbar menu |
| `TrailSeedLoader.seedIfNeeded` | app launch / TrackingView appear | production call site | ✗ NOT_WIRED | `seedIfNeeded()` defined but **zero production call sites** — trails never seeded |
| `TripTracker/Info.plist` | `Secrets.xcconfig` | `$(NPS_API_KEY)` substitution | ✓ WIRED | `baseConfigurationReference` set on Debug + Release |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|-------------------|--------|
| `TrailsListView` / `TrailsListContent` | `@Query trails: [Trail]` | `TrailSeedLoader.seedIfNeeded()` (never called) | No | ✗ HOLLOW — query wired to SwiftData but store always empty because seeding never runs |
| `ParksListView` / `ParksListContent` | `@Query parks: [NationalPark]` | `NPSDataActor.fetchAndCacheParks()` (called from `.task`) | Yes (after NPS fetch) | ✓ FLOWING |
| `StatsView` | `stats: TrackingStats` | `computeStats(context:)` via `recomputeStats` | Yes (live queries) | ✓ FLOWING |
| `TrackingMapView` | `visitedPolygons: [MKOverlay]` | `GeoJSONLoader.loadVisitedOverlays` via `TrackingViewModel.loadGeoJSON` | Yes (bundled files) | ✓ FLOWING |
| `TrackingMapView` | `visitedParkAnnotations` / `allParkAnnotations` | `buildParkAnnotations(from:)` after NPS fetch | Yes (after NPS fetch) | ✓ FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| trails.json has 50+ valid trails | `python3 -c "import json; t=json.load(open('TripTracker/Resources/trails.json')); assert len(t)>=50"` | 74 trails, all valid | ✓ PASS |
| countries GeoJSON is valid FeatureCollection | `python3 -c "import json; d=json.load(open('TripTracker/Resources/countries-50m.geojson')); assert d['type']=='FeatureCollection'"` | 241 features | ✓ PASS |
| us-states GeoJSON is valid FeatureCollection | `python3 -c "import json; d=json.load(open('TripTracker/Resources/us-states-20m.geojson')); assert d['type']=='FeatureCollection'"` | 52 features | ✓ PASS |
| Secrets.xcconfig gitignored | `git check-ignore Secrets.xcconfig` | Confirmed ignored | ✓ PASS |
| TrailSeedLoader.seedIfNeeded() has a production call site | `grep -rn "seedIfNeeded" TripTracker/` | Only in `TrailSeedLoader.swift:70` (definition) — 0 call sites | ✗ FAIL |
| No migrationPlan: in TripTrackerApp | `grep -c "migrationPlan" TripTracker/App/TripTrackerApp.swift` | 0 | ✓ PASS |
| TRACK-08: no SavedPlacesMapView/Marker( in TrackingView | `grep -c "SavedPlacesMapView\|Marker(" TrackingView.swift` | 0 | ✓ PASS |

### Probe Execution

No phase-declared probes. SKIPPED.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|------------|-------------|--------|---------|
| TRACK-01 | 03-04 | User can mark a saved place as visited (records a date) | ✓ SATISFIED | `PlaceDetailView.swift`: `markVisited(place)` button; `MarkVisitedTests` GREEN |
| TRACK-02 | 03-04 | Visited places render with distinct visual state on main map | ✓ SATISFIED | `SavedPlacesMapView.swift:73` tints visited pins; pre-existing Phase 2 behavior extended |
| TRACK-03 | 03-06, 03-07 | Full-screen fill map of visited states/countries (Flighty-style hero) | ✓ SATISFIED | `TrackingMapView` UIViewRepresentable with `MKHybridMapConfiguration(elevationStyle: .realistic)` globe; teal polygon fills |
| TRACK-04 | 03-05, 03-06 | Polygons from bundled GeoJSON via MapKit polygon API — no third-party SDK | ✓ SATISFIED | `GeoJSONLoader` uses `MKGeoJSONDecoder` + `MKPolygon`/`MKMultiPolygon`; Natural Earth CC0 data bundled; UIViewRepresentable chosen over SwiftUI Map per documented plan decision (D-01) |
| TRACK-05 | 03-05, 03-06, 03-07 | User can browse national parks and mark parks as visited | ✓ SATISFIED | `ParksListView` + `ParkDetailSheet`; `NPSDataActor` fetches real NPS data; `buildParkAnnotations` pins parks on globe |
| TRACK-06 | 03-05, 03-07 | User can browse and mark hikes/trails as completed | ✗ BLOCKED | `TrailsListView` + `TrailDetailSheet` components are correct; `TrailSeedLoader.seedIfNeeded()` is NEVER called — Trail store is always empty on a fresh install |
| TRACK-07 | 03-04, 03-07 | Personal adventure stats: places, states, countries, parks, trails | ✓ SATISFIED | `computeStats()` + `recomputeStats()` + 3 `.onChange` closures; `StatsComputationTests` GREEN |
| TRACK-08 | 03-03, 03-07 | Tracking fill map is separate full-screen view — never composited with places pin map | ✓ SATISFIED | `TrackingView` contains only `TrackingMapView` (UIKit globe); grep -c "SavedPlacesMapView\|Marker(" = 0 |

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| `TrailSeedLoader.swift` | 70 | `seedIfNeeded()` defined but never called | 🛑 Blocker | TRACK-06 completely broken — trails tab always empty on fresh install |

No `TBD`, `FIXME`, `XXX`, or `HACK` markers found in any phase-modified file.

### Human Verification Required

#### 1. Trail Seeding Fix Needed First

**Test:** Apply the one-line fix — add `TrailSeedLoader.seedIfNeeded(context: modelContext)` to `TrackingView.swift`'s `.task {}` block — then run the app on iPhone 16 Pro simulator and open the Tracking tab.
**Expected:** 74 trails appear in the Trails tab immediately on first launch; each row shows `figure.hiking` icon, trail name, region.
**Why human:** The seeding gap is a code bug that must be fixed before any visual verification of TRACK-06 is possible. After fix, visual confirmation requires running the app.

#### 2. Globe Polygon Rendering Across Themes

**Test:** Run the app on iPhone 16 Pro simulator. Mark a place with a known US state (e.g. Utah). Open Tracking tab. Switch through all 6 theme presets (Forest, Navy, Sand, Sage, Stone, Dusk) in Settings.
**Expected:** The globe shows a teal (#00C48C) polygon fill for Utah's state boundary regardless of active theme. Accent colors and surface colors change per theme, but the teal fill remains constant.
**Why human:** Visual rendering and color accuracy require eyes-on verification. The `196/255` hardcode is confirmed in code but actual globe rendering must be observed.

#### 3. Show All Parks Toggle

**Test:** Open Tracking tab. Allow NPS fetch to complete (wait for parks list to populate). Drag sheet to peek state. Toggle "All parks" switch in the peek header.
**Expected:** Toggle ON: ~400 gray `leaf.fill` pins appear across the globe for all NPS parks. Toggle OFF: only visited (accent-tinted) park pins remain (empty if no parks visited).
**Why human:** Requires NPS API data to be cached in the simulator (DEMO_KEY has rate limits) and visual observation of pin count change.

#### 4. Stats Update Immediately After Mark Actions

**Test:** Open Places tab. Mark a saved place visited. Immediately navigate to Tracking tab.
**Expected:** The "Places" stat chip shows the incremented count without requiring a manual refresh. The peek header chips reflect the new count.
**Why human:** The `.onChange(of: visitedPlaces.count)` → `recomputeStats` chain is code-verified but the end-to-end timing (SwiftData autosave → @Query update → .onChange fire → chip refresh) requires live observation.

---

## Gaps Summary

**1 BLOCKER gap — TRACK-06 trail seeding not wired:**

`TrailSeedLoader.seedIfNeeded(context: modelContext)` is defined correctly in `TripTracker/Services/TrailSeedLoader.swift` but is never called from any production code. The `trails.json` resource exists and contains 74 valid trails. The `TrailsListContent` `@Query` is wired correctly. The single missing piece is the call site.

**Fix:** Add to `TrackingView.swift` inside the `.task {}` block:
```swift
TrailSeedLoader.seedIfNeeded(context: modelContext)
```
Place it after the `fetchParksIfNeeded` and before or after `loadGeoJSON` — order does not matter as it is synchronous and idempotent.

**Note on TRACK-04 / "MapPolygon" requirement text:** REQUIREMENTS.md says "via `MapPolygon`" but the implementation uses `MKPolygon` (UIKit-level polygon) via `UIViewRepresentable` + `MKMapViewDelegate`. This is a deliberate architectural decision explicitly documented in Plan 03-06 (D-01) — the SwiftUI `MapPolygon` overlay type was rejected because the SwiftUI `Map` content builder does not expose `MKMapViewDelegate` callbacks needed for custom polygon fill rendering. The spirit of the requirement ("use Apple's built-in polygon overlay, no third-party SDK") is satisfied. This is NOT flagged as a gap.

---

_Verified: 2026-05-28T23:12:10Z_
_Verifier: Claude (gsd-verifier)_
