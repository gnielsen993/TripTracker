---
phase: 01-foundation
plan: "01"
subsystem: testing
tags: [tdd, red-phase, foundation, test-infrastructure]
dependency_graph:
  requires: []
  provides:
    - TripTrackerTests/FoundationTests/SchemaV1Tests.swift
    - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
    - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
    - TripTrackerTests/Mocks/MockPlaceLookupService.swift
    - TripTrackerTests/Mocks/MockImportService.swift
    - TripTrackerTests/Mocks/MockPlannerEngine.swift
  affects:
    - Plan 01-02 (production code must satisfy these tests to turn GREEN)
tech_stack:
  added: []
  patterns:
    - Swift Testing (@Test, #expect) with @MainActor struct annotation
    - In-memory ModelContainer round-trip pattern for SwiftData tests
    - Stub protocol conformance pattern for service mocks (stubbedResults/stubbedError)
key_files:
  created:
    - TripTrackerTests/FoundationTests/SchemaV1Tests.swift
    - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
    - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
    - TripTrackerTests/Mocks/MockPlaceLookupService.swift
    - TripTrackerTests/Mocks/MockImportService.swift
    - TripTrackerTests/Mocks/MockPlannerEngine.swift
  modified: []
decisions:
  - "startDoesNotCrash() wraps start() call with try? to handle CKContainer error in test environment — live CloudKit account status tests require a real device"
  - "modelContainerInitializesWithCloudKitConfig() uses isStoredInMemoryOnly: true for test isolation — real CloudKit config validation is on-device only"
  - "PBXFileSystemSynchronizedRootGroup confirmed in use — files in TripTrackerTests/ are auto-included in test target by Xcode; no pbxproj edits required for test target membership"
metrics:
  duration: "143 seconds"
  completed_date: "2026-05-24"
  tasks_completed: 2
  tasks_total: 2
  files_created: 6
  files_modified: 0
requirements:
  - FOUND-01
  - FOUND-02
  - FOUND-04
  - FOUND-05
---

# Phase 1 Plan 01: TDD RED Phase — Foundation Test Files Summary

**One-liner:** Six TDD RED-phase test and mock files for SchemaV1, SyncStatusManager, SIWA sign-out contract, and three service protocol stubs — build fails with type-not-found errors until Wave 2 ships production code.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | RED: SchemaV1Tests + SyncStatusManagerTests + SIWAFlowTests | 3fab318 | TripTrackerTests/FoundationTests/ (3 files) |
| 2 | RED: Mock implementations for service protocols | 23eebc8 | TripTrackerTests/Mocks/ (3 files) |

## What Was Built

### Task 1: Foundation Test Files

**SchemaV1Tests** (`TripTrackerTests/FoundationTests/SchemaV1Tests.swift`):
- `makeContainer()` — in-memory ModelContainer helper using `ModelConfiguration(schema:, isStoredInMemoryOnly: true)`
- `savedPlaceRoundTrip()` — inserts `SavedPlace(name: "Zion Narrows", type: .hike, region: "Utah")`, saves, fetches with `FetchDescriptor<SavedPlace>()`, asserts count == 1 and field values
- `schemaVersionIdentifier()` — asserts `SchemaV1.versionIdentifier == Schema.Version(1, 0, 0)`
- `modelContainerInitializesWithCloudKitConfig()` — asserts in-memory ModelContainer initializes without throwing (D-08, FOUND-01)

**SyncStatusManagerTests** (`TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift`):
- `@MainActor` annotated struct
- `initialStatusIsNil()` — asserts `SyncStatusManager().status == nil`
- `appleUserIDStorageAndClear()` — sets appleUserID, asserts stored, sets nil, asserts cleared
- `startDoesNotCrash()` — calls `manager.start()` with `try?` to handle CKContainer errors in test environment

**SIWAFlowTests** (`TripTrackerTests/FoundationTests/SIWAFlowTests.swift`):
- `@MainActor` annotated struct
- `signOutClearsUserID()` — D-02 contract: setting appleUserID = nil clears stored value
- `signOutPreservesNoOtherState()` — D-02 contract: sign-out does not alter status property
- `signedInStateReflectsStoredUserID()` — full set/assert/clear lifecycle

### Task 2: Mock Implementations

**MockPlaceLookupService** (`TripTrackerTests/Mocks/MockPlaceLookupService.swift`):
- `struct MockPlaceLookupService: PlaceLookupService`
- Properties: `var stubbedResults: [PlaceLookupResult] = []`, `var stubbedError: Error? = nil`
- `search(query:)` — throws stubbedError if set, else returns stubbedResults

**MockImportService** (`TripTrackerTests/Mocks/MockImportService.swift`):
- `struct MockImportService: ImportService`
- Properties: `var stubbedCandidate: ImportedPlaceCandidate? = nil`, `var stubbedError: Error? = nil`
- `extractPlace(from:)` — throws stubbedError if set, else returns stubbedCandidate or default

**MockPlannerEngine** (`TripTrackerTests/Mocks/MockPlannerEngine.swift`):
- `struct MockPlannerEngine: PlannerEngine`
- Properties: `var stubbedResult: [PersistentIdentifier] = []`, `var stubbedError: Error? = nil`
- `generateDayTrip(from:startingAt:)` — throws stubbedError if set, else returns stubbedResult

## RED State Confirmation

The project is now in TDD RED state:

- Test files reference `SchemaV1` (type not found — `SchemaV1.swift` ships in Plan 02)
- Test files reference `SyncStatusManager` (type not found — `SyncStatusManager.swift` ships in Plan 02)
- Mock files reference `PlaceLookupService`, `ImportService`, `PlannerEngine` (not found — service protocols ship in Plan 02/03)
- The production target (`TripTracker`) compiles clean — errors are in test target only
- Errors are type-not-found compile errors, NOT logic bugs in the test code

## Deviations from Plan

None - plan executed exactly as written.

## Known Stubs

None. All test files directly test defined behaviors; no stub values flow to UI rendering.

## Threat Flags

No new network endpoints, auth paths, file access patterns, or schema changes introduced. Files are test-target-only. T-01-01 mitigation confirmed: `PBXFileSystemSynchronizedRootGroup` is in use — all files under `TripTrackerTests/` are automatically included in the test target by Xcode and will never appear in the production target.

## TDD Gate Compliance

- RED gate: Two `test(01-01)` commits establish the failing test baseline (3fab318, 23eebc8)
- GREEN gate: Pending Plan 02 (production code will satisfy these tests without modification)
- REFACTOR gate: Will be evaluated after GREEN

## Self-Check: PASSED

Files confirmed present:
- FOUND: TripTrackerTests/FoundationTests/SchemaV1Tests.swift
- FOUND: TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
- FOUND: TripTrackerTests/FoundationTests/SIWAFlowTests.swift
- FOUND: TripTrackerTests/Mocks/MockPlaceLookupService.swift
- FOUND: TripTrackerTests/Mocks/MockImportService.swift
- FOUND: TripTrackerTests/Mocks/MockPlannerEngine.swift

Commits confirmed:
- FOUND: 3fab318 (Task 1)
- FOUND: 23eebc8 (Task 2)
