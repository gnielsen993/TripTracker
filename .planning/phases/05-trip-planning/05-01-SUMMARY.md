---
phase: 05-trip-planning
plan: "01"
subsystem: trip-planning-foundation
tags: [swiftdata, schema-migration, routing-service, feasibility-engine, map-export, tdd-red, tdd-green]
dependency_graph:
  requires: []
  provides: [SchemaV4, RoutingService, FeasibilityEngine, MapExportService, PlannerEngine-v2, Wave0-TDD-tests]
  affects: [TripTrackerApp, all-test-containers, Plans-05-02-05-03-05-04]
tech_stack:
  added:
    - DefaultPlannerEngine stub (compiles RED tests against PlannerEngine protocol)
    - RoutingService Sendable protocol + DefaultRoutingService + MockRoutingService
    - FeasibilityEngine pure functions (no SwiftData dependency)
    - MapExportService pure static URL-construction (URLComponents, no string concat)
    - haversine function (file-level, earthRadiusMeters=6_371_000)
    - RoutingConstants.avgSpeedMPS = 55_000/3_600
  patterns:
    - Plan-less additive SchemaV4 migration (FitnessTracker playbook)
    - Cross-version test container pinning (all containers → SchemaV4.models)
    - iOS 26 MKMapItem(location:address:) replacing deprecated MKPlacemark(coordinate:)
    - URLComponents + URLQueryItem for all external URL construction (T-05-01)
    - Coordinate clamping before routing calls (T-05-02)
key_files:
  created:
    - TripTracker/Models/SchemaV4.swift
    - TripTracker/Models/SavedPlace+Coordinate.swift
    - TripTracker/Services/RoutingService.swift
    - TripTracker/Services/MapExportService.swift
    - TripTracker/Services/DefaultPlannerEngine.swift
    - TripTracker/Core/FeasibilityEngine.swift
    - TripTrackerTests/Mocks/MockRoutingService.swift
    - TripTrackerTests/PlannerTests/RoutingServiceTests.swift
    - TripTrackerTests/PlannerTests/FeasibilityTests.swift
    - TripTrackerTests/PlannerTests/MapExportTests.swift
    - TripTrackerTests/PlannerTests/SchemaV4Tests.swift
    - TripTrackerTests/PlannerTests/ItineraryEditingTests.swift
    - TripTrackerTests/PlannerTests/TripCompletionTests.swift
    - TripTrackerTests/PlannerTests/DayTripGenerationTests.swift (RED until 05-02)
    - TripTrackerTests/PlannerTests/MultiDayClusteringTests.swift (RED until 05-03)
  modified:
    - TripTracker/App/TripTrackerApp.swift (SchemaV4 registration)
    - TripTracker/Models/SchemaV3.swift (removed typealias block)
    - TripTracker/Services/PlannerEngine.swift (generateMultiDayTrip added)
    - TripTrackerTests/Mocks/MockPlannerEngine.swift (generateMultiDayTrip added)
    - TripTrackerTests/TrackingTests/MarkVisitedTests.swift (SchemaV4 container)
    - TripTrackerTests/TrackingTests/SchemaV2Tests.swift (SchemaV4 container)
    - TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift (SchemaV4 container)
    - TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift (SchemaV4 container)
    - TripTrackerTests/CoreSaveLoopTests/ViewportPredicateTests.swift (SchemaV4 container)
    - TripTrackerTests/FoundationTests/SchemaV1Tests.swift (SchemaV4 container)
    - TripTrackerTests/ImportTests/ImportConfirmViewTests.swift (SchemaV4 container)
    - TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift (SchemaV4 container)
    - TripTrackerTests/TrackingTests/NPSParserTests.swift (SchemaV4 container)
    - TripTrackerTests/TrackingTests/StatsComputationTests.swift (SchemaV4 container)
    - TripTrackerTests/TrackingTests/TrailSeedLoaderTests.swift (SchemaV4 container)
decisions:
  - "D-13 implemented: SchemaV4 additive migration with no migrationPlan: parameter anywhere"
  - "D-06 implemented: RoutingService Sendable protocol isolates MKDirections behind a mockable boundary"
  - "D-07 implemented: haversineMeters() free function provides fallback when MKDirections is unavailable"
  - "D-16 established: DefaultPlannerEngine stub enforces on-device deterministic planning; no live AI calls"
  - "D-03 established: FeasibilityEngine.checkExcessiveDriving uses 6h default threshold (parameterizable)"
  - "D-05 established: FeasibilityEngine.checkBacktracking uses 40% detour threshold"
  - "Cross-version container pitfall resolved: all test containers must register SchemaV4.models because SavedPlace typealias now resolves to SchemaV4.SavedPlace"
metrics:
  duration_minutes: 90
  completed_date: "2026-06-19"
  tasks_completed: 3
  tasks_total: 3
  files_changed: 31
---

# Phase 05 Plan 01: Trip Planning Foundation Summary

Establishes the shared foundation for Phase 5: additive SchemaV4 SwiftData models (TripPlan + ItineraryItem), Sendable service protocol boundaries (RoutingService, PlannerEngine v2), pure-function FeasibilityEngine and MapExportService, and all 8 Wave 0 TDD test files.

## Tasks Completed

| Task | Description | Commit | Status |
|------|-------------|--------|--------|
| 1 | SchemaV4 additive models, schema swap, test container updates | 86f86b5 | Done |
| 2 | Service protocols, FeasibilityEngine, MapExportService + mocks | 35505d0 | Done |
| 3 | Wave 0 TDD test files + SchemaV4 container migration fix | 7a48892 | Done |

## Test Results

**GREEN (pass now):** RoutingServiceTests (7/7), FeasibilityTests (10/10), MapExportTests (8/8), SchemaV4Tests (7/7), ItineraryEditingTests (2/2), TripCompletionTests (3/3), MarkVisitedTests (2/2), SchemaV2Tests (5/5), SchemaV1Tests (3/3), and all pre-existing test suites.

**RED (expected, until future plans):**
- DayTripGenerationTests (3/3 fail) — RED until Plan 05-02 implements DefaultPlannerEngine.generateDayTrip
- MultiDayClusteringTests (3/3 fail) — RED until Plan 05-03 implements DefaultPlannerEngine.generateMultiDayTrip

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] SwiftData cross-version schema cast crash (Pitfall 5)**
- **Found during:** Task 3 verification — all test suites crashing at 0.000 seconds
- **Issue:** Adding SchemaV4.swift introduced a new top-level typealias `SavedPlace = SchemaV4.SavedPlace`. Every existing test container was created with `Schema(SchemaV3.models)`, which does not include `SchemaV4.SavedPlace`. When tests called `FetchDescriptor<SavedPlace>()` (now resolving to `SchemaV4.SavedPlace`), SwiftData triggered `_assertionFailure` — crashing the entire test host process before any test ran.
- **Fix:** Updated all 12 remaining test files that used `Schema(SchemaV3.models)` to `Schema(SchemaV4.models)`. This is the canonical fix per the FitnessTracker Schema Migration Playbook (project memory: cross-version test cast crash).
- **Files modified:** 10 test files across CoreSaveLoopTests, TrackingTests, ImportTests, FoundationTests
- **Commit:** 7a48892

**2. [Rule 1 - Bug] Wrong expected distance in haversineDistanceBetweenKnownCoordinates test**
- **Found during:** Task 3 test run — test failed even after crash fix
- **Issue:** Test expected `~80,000 m` between Zion Visitor Center and Bryce Canyon Visitor Center. Actual haversine (R=6,371,000) between those coordinates: 89,674 m. The original expected value was a rough estimate, not computed.
- **Fix:** Updated expected value to 89,674 m with ±1% tolerance.
- **Commit:** 7a48892

**3. [Rule 1 - Bug] Incorrect pipe assertion in googleMapsURLForThreeStopsContainsWaypoints**
- **Found during:** Task 3 test run — MapExportTests.googleMapsURLForThreeStopsContainsWaypoints failed
- **Issue:** Test asserted the URL contains `|` or `%7C` (pipe-delimiter). Google Maps pipe syntax only appears when there are 2+ intermediate stops. With exactly 3 total stops (1 intermediate), there is no pipe. `URLComponents` correctly omits the pipe, but the test was wrong.
- **Fix:** Kept the 3-stop assertion for waypoints= presence; added a 4-stop sub-test that correctly verifies pipe-delimiter when 2 intermediate stops exist.
- **Commit:** 7a48892

**4. [Rule 2 - Missing] DefaultPlannerEngine stub required for RED tests to compile**
- **Found during:** Task 3 file creation — DayTripGenerationTests and MultiDayClusteringTests reference `DefaultPlannerEngine` which ships in Plans 05-02/05-03
- **Issue:** Without any conforming type, the RED test files cannot compile, making them a build error rather than test failures.
- **Fix:** Created `TripTracker/Services/DefaultPlannerEngine.swift` as a minimal stub that conforms to `PlannerEngine` but throws `PlannerError.notImplemented` from both methods. This satisfies the TDD RED contract: tests compile, run, and fail at runtime.
- **Commit:** 7a48892

**5. [Observation] TripTrackerApp.swift linter reversion**
- During execution the system notification indicated the linter reverted `TripTrackerApp.swift` to `SchemaV3.models`. The file was re-edited to use `SchemaV4.models`; the working tree and HEAD match correctly. The commit `86f86b5` (Task 1) already contains the SchemaV4 registration.

## Threat Surface Scan

No new network endpoints, auth paths, or trust boundary changes introduced. MapExportService constructs Google Maps URLs client-side (no outbound requests from this code). RoutingService.refinedDriveTime uses Apple MKDirections only (Apple-first, T-05-03 satisfied). No new files write to disk outside SwiftData's managed store.

## Known Stubs

| Stub | File | Reason |
|------|------|--------|
| `DefaultPlannerEngine.generateDayTrip` throws `.notImplemented` | TripTracker/Services/DefaultPlannerEngine.swift | Ships in Plan 05-02 |
| `DefaultPlannerEngine.generateMultiDayTrip` throws `.notImplemented` | TripTracker/Services/DefaultPlannerEngine.swift | Ships in Plan 05-03 |

These stubs are intentional (TDD RED gate). They will be replaced by Plans 05-02 and 05-03.

## Self-Check: PASSED

All 11 key files verified on disk. All 3 task commits confirmed in git log:
- 86f86b5: feat(05-01): SchemaV4 additive models + schema swap + test container updates
- 35505d0: feat(05-01): service protocols, FeasibilityEngine, MapExportService + mocks
- 7a48892: test(05-01): Wave 0 TDD test files + SchemaV4 container migration fix
