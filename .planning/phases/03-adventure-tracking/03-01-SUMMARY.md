---
phase: 03-adventure-tracking
plan: 01
subsystem: models-and-tests
tags: [swiftdata, schema-migration, tdd, tracking, nps-api]
dependency_graph:
  requires: []
  provides:
    - SchemaV2 VersionedSchema (4 models)
    - TrackingEnums (TrailDifficulty, CompletionEntityKind)
    - NPSService protocol + NPSDataActor skeleton
    - Six RED test suites for TrackingTests
  affects:
    - TripTrackerApp.swift (schema upgraded to V2)
    - SchemaV1.swift (typealias removed)
    - TripTrackerTests target (6 new test files)
tech_stack:
  added: []
  patterns:
    - Plan-less additive SwiftData migration (SchemaV2 adds 3 models to frozen V1 SavedPlace)
    - @ModelActor actor for background SwiftData writes
    - NPSService protocol for mockable service injection (mirrors ImportService pattern)
    - Swift Testing @Test + #expect pattern for all test files
key_files:
  created:
    - TripTracker/Models/SchemaV2.swift
    - TripTracker/Models/TrackingEnums.swift
    - TripTracker/Services/NPSDataActor.swift
    - TripTrackerTests/Mocks/MockNPSService.swift
    - TripTrackerTests/TrackingTests/SchemaV2Tests.swift
    - TripTrackerTests/TrackingTests/MarkVisitedTests.swift
    - TripTrackerTests/TrackingTests/NPSParserTests.swift
    - TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift
    - TripTrackerTests/TrackingTests/StatsComputationTests.swift
    - TripTrackerTests/TrackingTests/TrailSeedLoaderTests.swift
  modified:
    - TripTracker/Models/SchemaV1.swift (removed typealias SavedPlace)
    - TripTracker/App/TripTrackerApp.swift (upgraded to SchemaV2.models)
decisions:
  - "Plan-less ModelContainer init with no migrationPlan: argument — CloudKit + SwiftData checksum safety (FitnessTracker playbook)"
  - "NPSPark.latitude and .longitude typed as String — NPS API returns string-encoded coordinates requiring Double() conversion"
  - "SchemaV2.SavedPlace is verbatim frozen copy of SchemaV1.SavedPlace — field names locked; same defaults, same init"
  - "No @Attribute(.unique) on any V2 model — CloudKit incompatible"
  - "MockNPSService confined to TripTrackerTests target only (T-03-03 mitigation)"
metrics:
  duration_seconds: 438
  completed_date: "2026-05-26"
  tasks_completed: 3
  files_changed: 12
---

# Phase 3 Plan 1: SchemaV2 + Tracking RED Tests Summary

Plan 03-01 established the TDD RED foundation for Phase 3 adventure tracking: SchemaV2 VersionedSchema with frozen SavedPlace + three new models (NationalPark, Trail, CompletionRecord), TrackingEnums, NPSService protocol with @ModelActor skeleton, MockNPSService, and six failing test suites anchoring every TRACK requirement.

## What Was Built

### Task 1: SchemaV2 + TrackingEnums (commit 2fb70ce)

Created `TripTracker/Models/SchemaV2.swift` with `enum SchemaV2: VersionedSchema`, `versionIdentifier = Schema.Version(2, 0, 0)`, and four nested `@Model final class` types:
- `SavedPlace` — verbatim frozen copy of SchemaV1.SavedPlace (identical field names, defaults, init, computed accessors)
- `NationalPark` — parkCode, name, fullName, descriptionText, latitude, longitude, states, isVisited, visitedAt, cachedAt (all property-level defaulted)
- `Trail` — name, region, difficultyRaw, descriptionText, isCompleted, completedAt + computed `difficulty: TrailDifficulty`
- `CompletionRecord` — entityKindRaw, entityID, visitedAt, ratingRaw, notes + computed `entityKind: CompletionEntityKind`

Created `TripTracker/Models/TrackingEnums.swift` with `TrailDifficulty` (easy/moderate/hard/strenuous, `displayName`) and `CompletionEntityKind` (savedPlace/nationalPark/trail), both `String, CaseIterable, Codable, Sendable`.

Removed `typealias SavedPlace = SchemaV1.SavedPlace` from SchemaV1.swift; `typealias SavedPlace = SchemaV2.SavedPlace` is now the sole source. Updated `TripTrackerApp.swift` to `Schema(SchemaV2.models)` with no `migrationPlan:` argument.

Zero `@Attribute(.unique)` usage (CloudKit-safe).

### Task 2: NPSService protocol + actor skeleton + MockNPSService (commit 02d7b40)

Created `TripTracker/Services/NPSDataActor.swift` with:
- `protocol NPSService: Sendable { func fetchAndCacheParks(apiKey: String) async throws }`
- `struct NPSParksResponse: Codable, Sendable` + `struct NPSPark: Codable, Sendable` with `latitude: String` and `longitude: String` (NPS API pitfall: coordinates are string-encoded)
- `@ModelActor actor NPSDataActor: NPSService` with skeleton body that throws `NSError(domain: "NPSDataActor", code: -1)` until Plan 03-05
- `static func decodeParks(from data: Data) throws -> [NPSPark]` — unit-testable parser without network

Created `TripTrackerTests/Mocks/MockNPSService.swift` (TripTrackerTests target only): `struct MockNPSService: NPSService` with `stubbedError` and `callCount` fields, mirroring `MockImportService.swift` pattern.

### Task 3: Six RED test suites (commit 61b3e8c)

Created all six files under `TripTrackerTests/TrackingTests/`, each with a `makeContainer()` helper using `Schema(SchemaV2.models)` in-memory:

| File | TRACK Req | Status |
|------|-----------|--------|
| SchemaV2Tests.swift | TRACK-08 | Passes (V2 symbols exist) |
| MarkVisitedTests.swift | TRACK-01 | RED — references `markVisited`/`unmarkVisited` (03-04) |
| NPSParserTests.swift | TRACK-05 | Partially passes (`decodeParks` exists); `modelActorInsertsParks` tests skeleton throws |
| GeoJSONLoaderTests.swift | TRACK-04 | RED — references `GeoJSONLoader` (03-05) |
| StatsComputationTests.swift | TRACK-07 | RED — references `computeStats`/`TrackingStats` (03-04) |
| TrailSeedLoaderTests.swift | TRACK-06 | RED — references `TrailSeedLoader` (03-05) |

Test run confirms RED: `GeoJSONLoaderTests.swift` and `TrailSeedLoaderTests.swift` fail to compile with "cannot find `GeoJSONLoader`/`TrailSeedLoader` in scope". `MarkVisitedTests.swift` and `StatsComputationTests.swift` fail on `markVisited`/`unmarkVisited`/`computeStats`. This is the expected Wave 0 state.

## Deviations from Plan

None — plan executed exactly as written. The only minor adjustment was adding explicit `import Foundation` to all six test files (Swift 6 strict import visibility requires explicit imports even when available transitively in some contexts).

## TDD Gate Compliance

- RED gate: Task 3 created failing tests first — symbols `markVisited`, `unmarkVisited`, `computeStats`, `TrackingStats`, `GeoJSONLoader`, `TrailSeedLoader` do not exist in the production target
- GREEN gate: Will land in Plans 03-04 (mark-visited logic + stats) and 03-05 (GeoJSON + NPS fetch + trail seed)
- This plan is a pure `test(...)` + `feat(...)` combination for the RED foundation

## Known Stubs

| Stub | File | Reason |
|------|------|--------|
| `fetchAndCacheParks` throws immediately | NPSDataActor.swift | Skeleton — real NPS network fetch + SwiftData insert lands in Plan 03-05 |

This stub is intentional and documented. The `NPSParserTests.swift` tests for this stub behavior (`#expect(throws: (any Error).self)`). Plan 03-05 will replace the skeleton body with the full implementation.

## Threat Surface Scan

No new network endpoints, auth paths, file access patterns, or schema changes at trust boundaries beyond what was declared in the plan threat model.

- T-03-01 (mitigated): No `@Attribute(.unique)` in SchemaV2.swift — verified via grep returning 0
- T-03-02 (mitigated): `NPSPark.latitude/longitude` typed as `String`; `Double()` conversion deferred to 03-05 insert logic
- T-03-03 (mitigated): MockNPSService lives in TripTrackerTests target only — confirmed via `@testable import` and file location

## Self-Check: PASSED

All created files confirmed present via Read tool. All commits verified in git log:

| Commit | Description |
|--------|-------------|
| 2fb70ce | feat(03-01): SchemaV2 + TrackingEnums (model contracts) |
| 02d7b40 | feat(03-01): NPSService protocol + Codable structs + actor skeleton + MockNPSService |
| 61b3e8c | test(03-01): six RED test suites for TRACK behaviors (Wave 0 TDD anchor) |

Build: `xcodebuild build` exits 0 (BUILD SUCCEEDED confirmed).
Test run: TrackingTests RED as expected — GeoJSONLoader, TrailSeedLoader, markVisited, computeStats symbols missing until Plans 03-04/03-05.
