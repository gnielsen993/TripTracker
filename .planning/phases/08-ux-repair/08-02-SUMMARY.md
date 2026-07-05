---
phase: 08-ux-repair
plan: "02"
subsystem: tracking
tags: [region-resolver, canonical-identity, stateCode, countryCode, passport, geojson-fill, stats, swiftdata, tdd, audit-02]
dependency_graph:
  requires: []
  provides:
    - "ReverseGeocoding protocol + MapKitReverseGeocoder (iOS 26 MKReverseGeocodingRequest)"
    - "RegionCatalog: USPS code↔GeoJSON-name + ISO country code lookup (single source of truth)"
    - "RegionResolver: coordinate/placemark → canonical stateCode/countryCode with reverse-geocode fallback"
    - "SavedPlace.stateCode + SavedPlace.countryCode (additive optional fields, plan-less SchemaV4)"
    - "AddPlaceViewModel.save() populates canonical fields at save time on all capture paths"
    - "TrackingStats.statesVisited keys off stateCode not free-text region"
    - "TrackingView GeoJSON fill translates canonical codes to feature names via RegionCatalog"
    - "AUDIT-02 resolved"
  affects:
    - TripTracker/Models/SchemaV4.swift
    - TripTracker/Services/RegionResolver.swift
    - TripTracker/Features/Capture/AddPlaceViewModel.swift
    - TripTracker/Features/Capture/AddPlaceConfirmView.swift
    - TripTracker/Features/Capture/ImportConfirmView.swift
    - TripTracker/Features/Tracking/TrackingStats.swift
    - TripTracker/Features/Tracking/TrackingView.swift
    - TripTrackerTests/TrackingTests/RegionResolverTests.swift
    - TripTrackerTests/TrackingTests/StatsComputationTests.swift
    - TripTrackerTests/Mocks/MockReverseGeocoder.swift
tech_stack:
  added:
    - "MKReverseGeocodingRequest (iOS 26) — reverse geocoding in MapKitReverseGeocoder"
  patterns:
    - "Protocol injection: ReverseGeocoding protocol isolates MapKit geocoder behind a mockable boundary"
    - "RegionCatalog enum: nonisolated(unsafe) static dictionaries as single source of truth for code↔name tables"
    - "@MainActor final class RegionResolver injected into AddPlaceViewModel (default production geocoder; test mock via init)"
    - "Additive optional SwiftData fields: property-level default nil, plan-less ModelContainer (FitnessTracker playbook)"
    - "Code→GeoJSON-name translation at TrackingView boundary (single translation point, before loadGeoJSON)"
key_files:
  created:
    - TripTracker/Services/RegionResolver.swift
  modified:
    - TripTracker/Models/SchemaV4.swift
    - TripTracker/Features/Capture/AddPlaceViewModel.swift
    - TripTracker/Features/Capture/AddPlaceConfirmView.swift
    - TripTracker/Features/Capture/ImportConfirmView.swift
    - TripTracker/Features/Tracking/TrackingStats.swift
    - TripTracker/Features/Tracking/TrackingView.swift
    - TripTrackerTests/TrackingTests/RegionResolverTests.swift
    - TripTrackerTests/TrackingTests/StatsComputationTests.swift
decisions:
  - "D-08-02-01: Single home for code↔name table placed in RegionCatalog (inside RegionResolver.swift) — referenced from TrackingView; never duplicated"
  - "D-08-02-02: Code→GeoJSON-name translation done in TrackingView (build sets → translate → pass feature names to loadGeoJSON) — one translation point"
  - "D-08-02-03: RegionResolver is @MainActor final class (matches AddPlaceViewModel isolation) with injected ReverseGeocoding — default MapKitReverseGeocoder, test mock via init"
  - "D-08-02-04: MapKitReverseGeocoder uses nonisolated(unsafe) box + Task.detached to run non-Sendable MKReverseGeocodingRequest off main actor (Swift 6 strict concurrency)"
metrics:
  duration: 45
  completed: "2026-07-04"
  tasks_completed: 2
  files_modified: 8
  files_created: 1
---

# Phase 08 Plan 02: Canonical Region Identity + Passport Re-key Summary

**One-liner:** RegionResolver resolves coordinates to canonical USPS stateCode/countryCode at save time (with MKReverseGeocodingRequest fallback), fixing the three-root vocabulary mismatch that prevented save→visit→Passport from working end-to-end.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 RED | RegionResolverTests + MockReverseGeocoder (TDD RED) | 714a012 | RegionResolverTests.swift, MockReverseGeocoder.swift |
| 1 GREEN | RegionResolver + canonical fields + save-time resolution | 1ec7b92 | SchemaV4.swift, RegionResolver.swift, AddPlaceViewModel.swift, AddPlaceConfirmView.swift, ImportConfirmView.swift |
| 2 | Canonical stats + code→GeoJSON-name fill + Passport re-key | 347c9e6 | TrackingStats.swift, TrackingView.swift, RegionResolverTests.swift, StatsComputationTests.swift |

## What Was Built

### Task 1 RED — RegionResolverTests + MockReverseGeocoder (commit 714a012)

Created `TripTrackerTests/Mocks/MockReverseGeocoder.swift` conforming to `ReverseGeocoding` protocol. Returns canned `(stateCode, countryCode)` for given coordinates (keyed by 4-decimal rounded string). Static factory methods: `stubbedUS(lat:lon:stateCode:)` and `stubbedInternational(lat:lon:countryCode:)`.

Created `TripTrackerTests/TrackingTests/RegionResolverTests.swift` with 5 failing `@Test` cases in `@MainActor struct RegionResolverTests`:
- 2-letter admin area ("UT") passes through without calling geocoder
- nil admin area → reverse-geocode fallback fires and returns mock result
- Full state name ("Utah") maps to USPS code ("UT") without geocoder call
- Non-US coordinate → countryCode returned, stateCode nil
- Free-text descriptive region ("Southern Utah") → stateCode nil

### Task 1 GREEN — Canonical fields + RegionResolver + save-time wiring (commit 1ec7b92)

**SchemaV4.swift:** Added two additive optional fields to `SavedPlace`:
- `var stateCode: String?` — USPS 2-letter code (e.g. "UT")
- `var countryCode: String?` — ISO 3166-1 alpha-2 (e.g. "US")
Both have property-level `nil` defaults; plan-less ModelContainer pattern (no `migrationPlan:` per FitnessTracker playbook).

**RegionResolver.swift:** New file at `TripTracker/Services/RegionResolver.swift`:
- `protocol ReverseGeocoding: Sendable` — isolates MapKit geocoder behind mockable boundary
- `struct MapKitReverseGeocoder: ReverseGeocoding` — uses `MKReverseGeocodingRequest` (iOS 26; CLGeocoder is deprecated). Uses `nonisolated(unsafe)` box + `Task.detached` to run non-Sendable request off main actor (Swift 6 strict concurrency).
- `enum RegionCatalog` — single source of truth for: 50 USPS state codes ↔ GeoJSON feature names ("UT"→"Utah"); 100+ ISO country codes ↔ GeoJSON feature names ("US"→"United States of America"); reverse lookup (name → code)
- `@MainActor final class RegionResolver` — `resolve(latitude:longitude:administrativeArea:isoCountryCode:)` resolves in priority order: (1) known 2-letter USPS code, (2) full state name → code, (3) geocoder fallback. T-08-02-03: failures absorbed, never crash save path.

**AddPlaceViewModel.swift:**
- Added `var regionResolver: RegionResolver?` — injectable, lazily created
- Added `init(context:regionResolver:)` for test injection
- `save(...)` now accepts `administrativeArea: String? = nil, isoCountryCode: String? = nil` params
- Before `SavedPlace(...)` insert, calls `resolver.resolve(...)` and populates `stateCode`/`countryCode`

**AddPlaceConfirmView.swift:** `performSave` threads `result.region` as `administrativeArea` and `result.country` as `isoCountryCode` into `viewModel.save(...)`.

**ImportConfirmView.swift:** `performSave` passes `administrativeArea: nil, isoCountryCode: nil` (no placemark available from URL extraction; RegionResolver falls back to reverse geocode).

### Task 2 — Canonical stats + GeoJSON fill re-key (commit 347c9e6)

**TrackingStats.swift:** `computeStats` now uses:
```swift
stats.statesVisited = Set(visited.compactMap { $0.stateCode }.filter { !$0.isEmpty }).count
stats.countriesVisited = Set(visited.compactMap { $0.countryCode }.filter { !$0.isEmpty }).count
```
Free-text `region` is no longer counted. A place with `region: "Southern Utah"` and `stateCode: nil` contributes 0 states.

**TrackingView.swift:** Both `.task` and `.onChange(of: visitedPlaces.count)` now:
1. Build `visitedStateCodes` from `$0.stateCode` (canonical USPS codes)
2. Translate via `RegionCatalog.geoJSONStateName(forCode:)` → full names GeoJSONLoader recognizes
3. Same for countries via `RegionCatalog.geoJSONCountryName(forCode:)`
4. Pass translated feature-name sets to `loadGeoJSON`/`scheduleGeoJSONLoad`

Single translation point — TrackingViewModel's `loadGeoJSON` signature unchanged (receives feature names, not codes).

**RegionResolverTests.swift extended:** Added `struct RegionCatalogTests` (8 tests for code↔name mapping) and `@MainActor struct CanonicalStatsTests` (3 SwiftData in-memory tests for stats dedup behavior).

**StatsComputationTests.swift updated (Rule 1 auto-fix):** The existing `countsVisitedPlacesStatesCountries` test used `region: "Utah"` to drive `statesVisited` — this broke after the canonical re-key. Updated to use `stateCode: "UT", countryCode: "US"`. `statsUpdateAfterMarkVisited` updated similarly (only checked `placesVisited`, no functional change needed).

## Acceptance Criteria Results

### Task 1

| Check | Result |
|-------|--------|
| `grep -c "var stateCode: String?" SchemaV4.swift` == 1 | PASS |
| `grep -c "var countryCode: String?" SchemaV4.swift` == 1 | PASS |
| `grep -c "migrationPlan" SchemaV4.swift` == 0 | PASS |
| `RegionResolver.swift` exists + `protocol ReverseGeocoding` present | PASS |
| `grep -c "MKReverseGeocodingRequest" RegionResolver.swift` >= 1 | PASS |
| `grep -c "CLGeocoder" RegionResolver.swift` == 0 | PASS |
| `grep -c "stateCode" AddPlaceViewModel.swift` >= 1 | PASS |
| `grep -c "region\|stateCode\|countryCode" AddPlaceConfirmView.swift` >= 1 | PASS |
| `grep -c "region\|stateCode\|countryCode" ImportConfirmView.swift` >= 1 | PASS |
| RegionResolverTests runs (>0 tests) and passes | PASS — 6 tests, all GREEN |

### Task 2

| Check | Result |
|-------|--------|
| `grep -c "stateCode" TrackingStats.swift` >= 1 | PASS |
| computeStats uses stateCode not `$0.region` | PASS |
| `grep -c "countryCode" TrackingStats.swift` >= 1 | PASS |
| `grep -c "stateCode\|countryCode" TrackingView.swift` >= 1 | PASS |
| code→GeoJSON-name lookup in exactly one file | PASS — RegionCatalog in RegionResolver.swift |
| "UT"→"Utah" test asserts (RegionCatalogTests) | PASS |
| Stats-dedup: "Southern Utah" free-text not counted | PASS — CanonicalStatsTests/placeWithNoStateCodeDoesNotInflateStateCount |
| All new tests pass | PASS — 17 total new/updated tests GREEN |
| xcodebuild BUILD SUCCEEDED | PASS |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] StatsComputationTests broke after canonical re-key**
- **Found during:** Task 2 implementation
- **Issue:** The existing `StatsComputationTests.countsVisitedPlacesStatesCountries` test drove `statesVisited` via `region: "Utah"` / `region: "Colorado"` (expected 2 states). After `computeStats` was re-keyed to `stateCode`, both fields were nil → `statesVisited` would be 0, not 2. Test would fail.
- **Fix:** Updated `StatsComputationTests` to use `stateCode: "UT"/"CO"` and `countryCode: "US"` on all inserted places. Test count adjusted (4 visited places, 2 state codes, 1 country code).
- **Files modified:** `TripTrackerTests/TrackingTests/StatsComputationTests.swift`
- **Commit:** 347c9e6

## Known Stubs

None — all paths are functional. Places saved before this plan have `stateCode: nil` / `countryCode: nil` and will show 0 states/countries on the Passport until re-saved or a future migration. This is acceptable behavior for the additive field pattern (FitnessTracker playbook).

## Human-Verify Note (from plan acceptance criteria)

To confirm end-to-end: save Zion National Park (Springdale, UT) via search → the place should persist with `stateCode: "UT"` (AddPlaceConfirmView passes `result.region` = administrativeArea from MapKit placemark, which resolves via RegionResolver). Mark it visited → Passport States chip should show >= 1, and the Utah polygon should fill on the globe.

## Threat Flags

None beyond the plan's threat register:
- T-08-02-01: MKReverseGeocodingRequest is first-party Apple MapKit — no new third-party egress
- T-08-02-02: Additive optional fields with plan-less ModelContainer — no migration risk
- T-08-02-03: Fallback only fires when administrativeArea is nil; failures absorbed (both codes may stay nil)

## Self-Check: PASSED

- `TripTracker/Services/RegionResolver.swift` — FOUND (created)
- `TripTracker/Models/SchemaV4.swift` — FOUND (modified)
- `TripTracker/Features/Capture/AddPlaceViewModel.swift` — FOUND (modified)
- `TripTracker/Features/Capture/AddPlaceConfirmView.swift` — FOUND (modified)
- `TripTracker/Features/Capture/ImportConfirmView.swift` — FOUND (modified)
- `TripTracker/Features/Tracking/TrackingStats.swift` — FOUND (modified)
- `TripTracker/Features/Tracking/TrackingView.swift` — FOUND (modified)
- `TripTrackerTests/TrackingTests/RegionResolverTests.swift` — FOUND (modified)
- `TripTrackerTests/TrackingTests/StatsComputationTests.swift` — FOUND (modified)
- Commit 714a012 — FOUND (test(08-02): add failing RegionResolverTests + MockReverseGeocoder (TDD RED))
- Commit 1ec7b92 — FOUND (feat(08-02): RegionResolver + canonical stateCode/countryCode fields + save-time resolution)
- Commit 347c9e6 — FOUND (feat(08-02): canonical stats + code→GeoJSON-name fill + Passport re-key)
