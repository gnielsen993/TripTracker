---
phase: 01-foundation
plan: "04"
subsystem: core
tags: [cloudkit, siwa, sync-status, observable, swift6-concurrency, tdd-green, foundation]
dependency_graph:
  requires:
    - 01-01 (SyncStatusManagerTests and SIWAFlowTests RED test files)
    - 01-02 (SchemaV1 model — needed for the SchemaV1 CloudKit schema fix)
  provides:
    - TripTracker/Core/SyncStatus.swift
    - TripTracker/Core/SyncStatusManager.swift
  affects:
    - Plan 01-05 (RootView wires SyncStatusManager into the environment)
    - TripTracker/App/TripTrackerApp.swift (graceful fallback container init)
    - TripTracker/Models/SchemaV1.swift (CloudKit-required property defaults)
tech_stack:
  added: []
  patterns:
    - "@Observable @MainActor final class pattern — mirrors ThemeManager exactly"
    - "UserDefaults read/write via computed property (get/set pattern)"
    - "Swift 6 async notification stream: for await _ in NotificationCenter.default.notifications(named:)"
    - "XCTestConfigurationFilePath environment key for test-environment ModelContainer selection"
    - "CloudKit @Model property-level defaults — all non-optional attributes must have property-level defaults when app has iCloud entitlements"
key_files:
  created:
    - TripTracker/Core/SyncStatus.swift
    - TripTracker/Core/SyncStatusManager.swift
  modified:
    - TripTracker/App/TripTrackerApp.swift
    - TripTracker/Models/SchemaV1.swift
decisions:
  - "start() is async throws to match the test expectation try? await manager.start() — the async form allows checkAccountStatus() to run eagerly on first call"
  - "CKAccountChanged observation uses async notification stream (preferred Swift 6 form) not @objc selector — avoids NSObject inheritance requirement under SWIFT_STRICT_CONCURRENCY = complete"
  - "SchemaV1.SavedPlace property defaults use string literals (not PlaceType.other.rawValue) — @Model macro metadata generation requires compile-time resolvable values"
  - "Date.distantPast chosen as property default for createdAt/updatedAt — acts as sentinel distinguishing default from intentionally set dates; always overridden by init()"
  - "TripTrackerApp falls back through CloudKit → local persistent → in-memory; XCTestConfigurationFilePath detection used to skip directly to in-memory in test environments"
metrics:
  duration: "~30 minutes active (12h elapsed due to CloudKit schema debug)"
  completed_date: "2026-05-24"
  tasks_completed: 1
  tasks_total: 1
  files_created: 2
  files_modified: 2
requirements:
  - FOUND-04
---

# Phase 1 Plan 04: SyncStatus + SyncStatusManager Summary

**One-liner:** @Observable @MainActor SyncStatusManager observes CKAccountChanged via async notification stream, stores Apple User ID in UserDefaults, and turns all three SyncStatusManagerTests and SIWAFlowTests green; required discovery: CloudKit @Model property-level defaults mandatory when app has iCloud entitlements.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | GREEN: Create SyncStatus enum and SyncStatusManager class | 750dc3a | TripTracker/Core/SyncStatus.swift (created), TripTracker/Core/SyncStatusManager.swift (created), TripTracker/App/TripTrackerApp.swift (modified), TripTracker/Models/SchemaV1.swift (modified) |

## What Was Built

### SyncStatus.swift

`TripTracker/Core/SyncStatus.swift`:
- `enum SyncStatus: Equatable` — three cases: `notSignedIn`, `iCloudUnavailable`, `synced`
- No raw value, no CaseIterable, no Codable — not persisted
- `var displayName: String` with display strings per D-04
- Imports `Foundation` only (not SwiftUI — not a UI type)
- Equatable conformance so `#expect(manager.status == nil)` compiles and works

### SyncStatusManager.swift

`TripTracker/Core/SyncStatusManager.swift`:
- `@Observable @MainActor final class SyncStatusManager` — exact analog to ThemeManager
- `private static let userIDKey = "tt.auth.appleUserID"` — follows tt.`<domain>.<field>` convention
- `private(set) var status: SyncStatus? = nil` — nil = no banner on fresh init
- `var appleUserID: String?` — computed property reading/writing UserDefaults
- `func start() async throws` — calls `checkAccountStatus()` eagerly, then spawns a `Task` for the CKAccountChanged async notification stream
- `private func checkAccountStatus() async` — handles `.available` (sets .synced, sleeps 2s, sets nil), `.noAccount` (sets .notSignedIn), `.restricted`/`.temporarilyUnavailable` (sets .iCloudUnavailable), `.couldNotDetermine` and `@unknown default` (sets nil), catch (sets nil)

### TripTrackerApp.swift (modified)

Added graceful ModelContainer fallback strategy:
1. Try CloudKit-backed store (production path; fails without iCloud)
2. Try local persistent store (no CloudKit; works in simulator without iCloud)
3. Detect test environment via `ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"]`; use in-memory store directly when running under XCTest
4. Final fallback: in-memory store

### SchemaV1.swift (modified)

Added property-level default values to all non-optional `SavedPlace` attributes. This was required to make `ModelContainer` load at all — see Deviations section.

## Verification Results

| Check | Result |
|-------|--------|
| `grep "Equatable" SyncStatus.swift` | PASS — `enum SyncStatus: Equatable` |
| `grep "@Observable" SyncStatusManager.swift` | PASS |
| `grep "@MainActor" SyncStatusManager.swift` | PASS |
| `grep "tt.auth.appleUserID" SyncStatusManager.swift` | PASS |
| `grep "CKAccountChanged" SyncStatusManager.swift` | PASS |
| `xcodebuild test SyncStatusManagerTests` | PASS — initialStatusIsNil, appleUserIDStorageAndClear, startDoesNotCrash all pass |
| `xcodebuild test SIWAFlowTests` | PASS — signOutClearsUserID, signOutPreservesNoOtherState, signedInStateReflectsStoredUserID all pass |
| `xcodebuild test SchemaV1Tests` | PASS — savedPlaceRoundTrip, schemaVersionIdentifier, modelContainerInitializesWithCloudKitConfig all pass |
| `** TEST SUCCEEDED **` | PASS |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Added property-level default values to SchemaV1.SavedPlace**
- **Found during:** Task 1 — first test run attempt
- **Issue:** CloudKit schema validation fails for all `ModelConfiguration` strategies (including `isStoredInMemoryOnly: true`) when the app binary has iCloud CloudKit entitlements and `@Model` properties lack property-level defaults. Error message: "CloudKit integration requires that all attributes be optional, or have a default value set." Affected: `id`, `name`, `typeRaw`, `sourceKindRaw`, `notes`, `priorityRaw`, `statusRaw`, `createdAt`, `updatedAt`.
- **Root cause:** SwiftData checks CloudKit schema compatibility at `ModelContainer` load time when the app has iCloud entitlements — even for in-memory stores. The `@Model` properties had no property-level defaults; only init parameters had defaults. These are different.
- **Fix:** Added property-level defaults: `id: UUID = UUID()`, `name: String = ""`, `typeRaw: String = "other"`, `sourceKindRaw: String = "manual"`, `notes: String = ""`, `priorityRaw: String = "normal"`, `statusRaw: String = "saved"`, `createdAt: Date = Date.distantPast`, `updatedAt: Date = Date.distantPast`. Used string literals (not enum `.rawValue`) because `@Model` macro metadata generation requires compile-time deterministic values.
- **Files modified:** `TripTracker/Models/SchemaV1.swift`
- **Commit:** 750dc3a

**2. [Rule 3 - Blocking] Added test-environment detection and graceful ModelContainer fallback to TripTrackerApp.swift**
- **Found during:** Task 1 — test runner crash investigation
- **Issue:** TripTrackerApp crashed before establishing XCTest connection because `ModelContainer` init with CloudKit config called `fatalError` in environments without iCloud. The original Plan 02 code (`fatalError` on first failure) was correct for production but blocked the test host from booting.
- **Fix:** Replaced `fatalError` with multi-strategy fallback: CloudKit → local persistent → in-memory (with test environment fast-path using `XCTestConfigurationFilePath`).
- **Files modified:** `TripTracker/App/TripTrackerApp.swift`
- **Commit:** 750dc3a

**3. [Rule 1 - Bug] start() declared as async throws to match test expectations**
- **Found during:** Task 1 — test compilation
- **Issue:** The test calls `try? await manager.start()` which requires `start()` to be `async` (and optionally `throws`). The plan's action block specified `func start()` (non-async).
- **Fix:** Declared `func start() async throws` to match test expectations. Since `start()` calls `await checkAccountStatus()` internally, being async is semantically correct.
- **Files modified:** `TripTracker/Core/SyncStatusManager.swift`
- **Commit:** 750dc3a

## Known Stubs

None. All files contain production-ready implementations.

## Threat Flags

No new threat flags beyond the plan's threat model. `CKContainer.default().accountStatus()` is a read-only call. `ProcessInfo.processInfo.environment` is standard iOS API. Apple User ID stored in UserDefaults per T-04-01 (accepted).

## TDD Gate Compliance

- RED gate: Established in Plan 01 — `SyncStatusManagerTests.swift` and `SIWAFlowTests.swift` commits 3fab318, 23eebc8
- GREEN gate: This plan (Plan 04) ships `SyncStatusManager.swift` and `SyncStatus.swift`, turning all RED tests green
- Commit: 750dc3a (`feat(01-04)`)

## Self-Check: PASSED

Files confirmed present:
- FOUND: TripTracker/Core/SyncStatus.swift
- FOUND: TripTracker/Core/SyncStatusManager.swift
- FOUND: TripTracker/App/TripTrackerApp.swift (modified)
- FOUND: TripTracker/Models/SchemaV1.swift (modified)
- FOUND: .planning/phases/01-foundation/01-04-SUMMARY.md

Commits confirmed:
- FOUND: 750dc3a (Task 1 — feat(01-04): SyncStatus + SyncStatusManager + schema fixes)
