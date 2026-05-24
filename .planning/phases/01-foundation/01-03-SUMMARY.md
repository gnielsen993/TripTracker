---
phase: 01-foundation
plan: "03"
subsystem: services
tags: [services, protocols, sendable, swift6, tdd-green, foundation]
dependency_graph:
  requires:
    - 01-01 (mock files that conform to these protocols)
  provides:
    - TripTracker/Services/PlaceLookupService.swift
    - TripTracker/Services/ImportService.swift
    - TripTracker/Services/PlannerEngine.swift
  affects:
    - Plan 01-01 (mock files now compile — type-not-found errors for service protocols resolved)
    - Phase 2 (capture flow will use PlaceLookupService)
    - Phase 4 (import pipeline will refine ImportService)
    - Phase 5 (trip planning will refine PlannerEngine)
tech_stack:
  added: []
  patterns:
    - Sendable protocol stub pattern — protocol + companion result struct, both Sendable, no concrete implementation
    - PBXFileSystemSynchronizedRootGroup — new Services/ directory auto-included in production target, no pbxproj edit required
    - PersistentIdentifier used as cross-boundary handle for SwiftData models (avoids passing @Model instances across actor boundaries)
key_files:
  created:
    - TripTracker/Services/PlaceLookupService.swift
    - TripTracker/Services/ImportService.swift
    - TripTracker/Services/PlannerEngine.swift
  modified: []
decisions:
  - "CLLocationCoordinate2D used directly in PlannerEngine protocol — C struct, expected Sendable in Swift 6 strict concurrency; compiler accepted without warning confirming Sendable conformance"
  - "PBXFileSystemSynchronizedRootGroup confirmed for Services/ directory — files auto-included in TripTracker production target by Xcode 26, no pbxproj modification needed"
  - "No concrete implementations in service protocol files — stubs only; Phase 2/4/5 will add implementations when the feature flows define exact signatures"
metrics:
  duration: "~8 minutes"
  completed_date: "2026-05-23"
  tasks_completed: 1
  tasks_total: 1
  files_created: 3
  files_modified: 0
requirements:
  - FOUND-05
---

# Phase 1 Plan 03: Service Protocol Stubs Summary

**One-liner:** Three Sendable service protocol stubs (PlaceLookupService, ImportService, PlannerEngine) in TripTracker/Services/ — resolves type-not-found errors in mock files, satisfying FOUND-05.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | GREEN: Create service protocol stubs | c6f94ab | TripTracker/Services/ (3 files) |

## What Was Built

### PlaceLookupService.swift

`TripTracker/Services/PlaceLookupService.swift`:
- `struct PlaceLookupResult: Sendable` with `name: String`, `latitude: Double?`, `longitude: Double?`
- `protocol PlaceLookupService: Sendable` with `func search(query: String) async throws -> [PlaceLookupResult]`
- File header: "Protocol stub. Phase 2 refines async signatures and return types once the capture flow defines what it needs."

### ImportService.swift

`TripTracker/Services/ImportService.swift`:
- `struct ImportedPlaceCandidate: Sendable` with `name: String`, `sourceURL: URL`, `confidence: Double` (0.0–1.0; Phase 4 replaces with typed enum)
- `protocol ImportService: Sendable` with `func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate`
- File header: "Protocol stub. Phase 4 (import pipeline) refines this."

### PlannerEngine.swift

`TripTracker/Services/PlannerEngine.swift`:
- `protocol PlannerEngine: Sendable` with `func generateDayTrip(from places: [PersistentIdentifier], startingAt origin: CLLocationCoordinate2D) async throws -> [PersistentIdentifier]`
- Imports: `Foundation`, `SwiftData`, `CoreLocation`
- File header: "Protocol stub. Phase 5 (trip planning) refines this. CLLocationCoordinate2D is a C struct — verify Sendable at implementation time."

## Verification Results

**Production target build:** `** BUILD SUCCEEDED **` — TripTracker target compiles clean with the three new service files.

**Test target build errors remaining (pre-existing from Plan 01 RED phase, Plan 02's responsibility):**
- `cannot find 'SyncStatusManager' in scope` — 3 errors in SyncStatusManagerTests.swift
- `cannot find 'SchemaV1' in scope` — 3 errors in SchemaV1Tests.swift

**Errors resolved by this plan (zero remaining):**
- `cannot find 'PlaceLookupService' in scope` — resolved
- `cannot find 'PlaceLookupResult' in scope` — resolved
- `cannot find 'ImportService' in scope` — resolved
- `cannot find 'ImportedPlaceCandidate' in scope` — resolved
- `cannot find 'PlannerEngine' in scope` — resolved

All three mock files (MockPlaceLookupService, MockImportService, MockPlannerEngine) compile without errors.

**Grep gate results:**
- `grep "protocol PlaceLookupService: Sendable"` — MATCH
- `grep "protocol ImportService: Sendable"` — MATCH
- `grep "protocol PlannerEngine: Sendable"` — MATCH
- `grep "struct PlaceLookupResult: Sendable"` — MATCH
- `grep "struct ImportedPlaceCandidate: Sendable"` — MATCH
- `grep "generateDayTrip"` in PlannerEngine.swift — MATCH

**Target membership:** Services/ directory is under `TripTracker/` which uses `PBXFileSystemSynchronizedRootGroup` — files are auto-included in production target only. No mock types appear in the production target.

## Deviations from Plan

None — plan executed exactly as written.

`CLLocationCoordinate2D` was used directly (not wrapped in a `Sendable Coordinate` struct). The compiler accepted it without warnings, confirming it is Sendable in Swift 6 strict concurrency context. The contingency described in the plan was not needed.

## Known Stubs

The three service protocols are intentional stubs by design — they contain only the minimal signature to compile. No stub values flow to UI rendering. The protocols will be refined in Phases 2, 4, and 5 when feature flows define exact signatures.

## Threat Flags

No new network endpoints, auth paths, file access patterns, or schema changes introduced. All files are protocol definitions in the production target. T-03-03 mitigation confirmed: mock files remain in TripTrackerTests only (they were created in Plan 01 and not moved). T-03-01 mitigation confirmed: CLLocationCoordinate2D accepted as Sendable by Swift 6 strict concurrency — no non-Sendable parameters in protocol signatures.

## Self-Check: PASSED

Files confirmed present:
- FOUND: TripTracker/Services/PlaceLookupService.swift
- FOUND: TripTracker/Services/ImportService.swift
- FOUND: TripTracker/Services/PlannerEngine.swift

Commits confirmed:
- FOUND: c6f94ab (Task 1 — feat(01-03): create Sendable service protocol stubs in Services/)
