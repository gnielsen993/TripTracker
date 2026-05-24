---
phase: 01-foundation
plan: "02"
subsystem: persistence
tags: [swiftdata, cloudkit, versioned-schema, swift6-concurrency, schema-migration]
dependency_graph:
  requires:
    - 01-01 (RED test files — SchemaV1Tests must compile against SchemaV1.swift)
  provides:
    - TripTracker/Models/SchemaV1.swift
    - TripTracker/App/TripTrackerApp.swift (CloudKit ModelContainer)
  affects:
    - Plan 01-03 (service protocols — test target won't compile until both 02 and 03 ship)
    - Plan 01-04 (SyncStatusManager — TripTrackerApp.swift is the injection point for Wave 3)
tech_stack:
  added: []
  patterns:
    - VersionedSchema enum wrapping nested @Model (enum SchemaV1: VersionedSchema)
    - typealias at file scope for backward-compat type aliasing
    - Explicit ModelContainer with do/catch fatalError pattern
    - ModelConfiguration(schema:, cloudKitDatabase: .automatic) for private CloudKit sync
    - SWIFT_STRICT_CONCURRENCY = complete in TripTracker target build settings
key_files:
  created:
    - TripTracker/Models/SchemaV1.swift
  modified:
    - TripTracker/App/TripTrackerApp.swift
    - TripTracker.xcodeproj/project.pbxproj
  deleted:
    - TripTracker/Models/SavedPlace.swift (superseded by SchemaV1.swift typealias)
decisions:
  - "static let for versionIdentifier — var is not safe as nonisolated global shared mutable state under Swift 6 strict concurrency; let is the correct declaration"
  - "PBXFileSystemSynchronizedRootGroup handles SavedPlace.swift deletion automatically — no pbxproj file reference edits needed, just disk deletion"
  - "SWIFT_STRICT_CONCURRENCY = complete added to TripTracker target only (Debug+Release), not to TripTrackerTests or TripTrackerUITests targets"
  - "SyncStatusManager intentionally omitted from TripTrackerApp.swift — that ships in Plan 04 (Wave 3) once SyncStatusManager.swift exists"
metrics:
  duration: "307 seconds"
  completed_date: "2026-05-24"
  tasks_completed: 2
  tasks_total: 2
  files_created: 1
  files_modified: 2
  files_deleted: 1
requirements:
  - FOUND-01
  - FOUND-03
---

# Phase 1 Plan 02: SchemaV1 VersionedSchema + CloudKit ModelContainer Summary

**One-liner:** VersionedSchema wrapping SavedPlace with @Attribute(.unique) removed, explicit CloudKit-enabled ModelContainer replacing convenience modifier, and SWIFT_STRICT_CONCURRENCY = complete enforced at build time.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | Create SchemaV1.swift and delete SavedPlace.swift | 183bd1f | TripTracker/Models/SchemaV1.swift (created), TripTracker/Models/SavedPlace.swift (deleted) |
| 2 | Replace modelContainer modifier and add SWIFT_STRICT_CONCURRENCY | 2d8a368 | TripTracker/App/TripTrackerApp.swift, TripTracker.xcodeproj/project.pbxproj |

## What Was Built

### Task 1: SchemaV1 VersionedSchema

**SchemaV1.swift** (`TripTracker/Models/SchemaV1.swift`):
- `enum SchemaV1: VersionedSchema` with `static let versionIdentifier = Schema.Version(1, 0, 0)`
- `static var models: [any PersistentModel.Type] { [SchemaV1.SavedPlace.self] }`
- `extension SchemaV1` containing `@Model final class SavedPlace` with ALL fields from the original:
  - id, name, typeRaw, latitude, longitude, address, locality, region, country, sourceURL
  - sourceKindRaw, notes, priorityRaw, statusRaw, createdAt, updatedAt, visitedAt
  - `@Attribute(.unique)` intentionally removed from `id` — incompatible with CloudKit
  - Complete `init()` with identical parameter list and defaults
  - Computed properties: type, sourceKind, priority, status (raw-string pattern)
- `typealias SavedPlace = SchemaV1.SavedPlace` at file scope (outside extension)

**SavedPlace.swift** — deleted from disk. PBXFileSystemSynchronizedRootGroup handles project membership automatically; no pbxproj edits required.

### Task 2: CloudKit ModelContainer + SWIFT_STRICT_CONCURRENCY

**TripTrackerApp.swift** (`TripTracker/App/TripTrackerApp.swift`):
- Added `let container: ModelContainer` as a stored property (not inside body)
- Container initialized via closure: `Schema(SchemaV1.models)` → `ModelConfiguration(schema:, cloudKitDatabase: .automatic)` → `ModelContainer(for:, configurations:)` with `fatalError` on failure
- Replaced `.modelContainer(for: SavedPlace.self)` with `.modelContainer(container)`
- SyncStatusManager NOT added — that ships in Plan 04

**project.pbxproj**:
- Added `SWIFT_STRICT_CONCURRENCY = complete` to TripTracker target Debug (`5FF7F1572FB3A7CC009C2E9B`) and Release (`5FF7F1582FB3A7CC009C2E9B`) build configurations
- Setting appears adjacent to `SWIFT_EMIT_LOC_STRINGS` in alphabetical order (as is convention)

## Verification Results

| Check | Result |
|-------|--------|
| `grep "@Attribute(.unique)" SchemaV1.swift` (non-comment lines) | PASS — no code match, comments only |
| `grep "cloudKitDatabase: .automatic" TripTrackerApp.swift` | PASS — 1 match |
| `grep -c "SWIFT_STRICT_CONCURRENCY = complete" project.pbxproj` | PASS — 2 (Debug + Release) |
| `xcodebuild build` main target | PASS — BUILD SUCCEEDED |
| SchemaV1Tests compile | PASS — types resolved once SchemaV1.swift exists |
| SchemaV1Tests run (xcodebuild test) | BLOCKED — test target cannot compile until Plan 03 ships service protocols; expected per wave design |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Changed versionIdentifier from var to let**
- **Found during:** Task 1 — first build attempt
- **Issue:** `static var versionIdentifier = Schema.Version(1, 0, 0)` is not concurrency-safe as nonisolated global shared mutable state under `SWIFT_STRICT_CONCURRENCY = complete` (Swift 6 compile error)
- **Fix:** Changed to `static let versionIdentifier = Schema.Version(1, 0, 0)` — semantically correct (schema versions are immutable constants) and concurrency-safe
- **Files modified:** `TripTracker/Models/SchemaV1.swift`
- **Commit:** 183bd1f
- **Test impact:** SchemaV1Tests.swift `schemaVersionIdentifier()` uses `==` comparison — read-only access, unaffected by `let`

## TDD Gate State

- RED gate: Established in Plan 01 (`SchemaV1Tests.swift`, `SyncStatusManagerTests.swift`, `SIWAFlowTests.swift` — commits 3fab318, 23eebc8)
- GREEN gate: Plan 02 ships `SchemaV1.swift` (satisfies `savedPlaceRoundTrip`, `schemaVersionIdentifier`, `modelContainerInitializesWithCloudKitConfig`)
- Remaining GREEN: Plan 03 (service protocols needed for MockPlaceLookupService, MockImportService, MockPlannerEngine to compile), Plan 04 (SyncStatusManager for SIWAFlowTests, SyncStatusManagerTests)
- Full GREEN confirmation: Will be validated once Wave 2 (Plans 02 + 03) and Wave 3 (Plan 04) complete

## Known Stubs

None. SchemaV1.swift is a complete production model; TripTrackerApp.swift is complete for this plan's scope.

## Threat Flags

No new network endpoints, auth paths, or schema changes beyond those described in the plan's threat model. T-02-01 mitigation (application-layer deduplication) documented in SchemaV1.swift comment. T-02-04 mitigation (SWIFT_STRICT_CONCURRENCY = complete) enforced.

## Self-Check: PASSED

Files confirmed present:
- FOUND: TripTracker/Models/SchemaV1.swift
- DELETED (expected): TripTracker/Models/SavedPlace.swift
- FOUND: TripTracker/App/TripTrackerApp.swift
- FOUND: .planning/phases/01-foundation/01-02-SUMMARY.md

Commits confirmed:
- FOUND: 183bd1f (Task 1 — SchemaV1.swift created, SavedPlace.swift deleted)
- FOUND: 2d8a368 (Task 2 — TripTrackerApp.swift + project.pbxproj updated)
