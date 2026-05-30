---
phase: 04-import-capture
plan: "01"
subsystem: import-foundation
tags: [schema-migration, import-service, queue-manager, tdd-red, fixtures]
dependency_graph:
  requires: []
  provides:
    - SchemaV3 frozen copy (active schema, plan-less migration)
    - ImportConfidence enum (high/medium/low typed confidence)
    - ImportedPlaceCandidate with coordinate field
    - ImportQueueManager FIFO URL queue over App Group UserDefaults
    - App Group entitlement (group.lauterstar.TripTracker)
    - PlaceSourceKind.kmzImport case
  affects:
    - TripTracker/App/TripTrackerApp.swift (schema wiring)
    - TripTrackerTests/Mocks/MockImportService.swift (updated contract)
tech_stack:
  added:
    - ImportQueueManager: @Observable @MainActor FIFO queue over App Group UserDefaults
    - ImportConfidence: typed enum replacing Double confidence field
  patterns:
    - Plan-less ModelContainer migration (no migrationPlan:) — FitnessTracker playbook
    - @Observable @MainActor + injectable UserDefaults (mirrors SyncStatusManager)
    - Frozen schema copy (SchemaV3 field-for-field copy of SchemaV2)
    - TDD RED stubs referencing downstream contracts (Plans 02 and 03)
key_files:
  created:
    - TripTracker/Models/SchemaV3.swift
    - TripTracker/Services/ImportQueueManager.swift
    - TripTrackerTests/ImportTests/URLExtractionTests.swift
    - TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift
    - TripTrackerTests/ImportTests/KMLParserTests.swift
    - TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift
    - TripTrackerTests/ImportTests/ImportQueueManagerTests.swift
    - TripTrackerTests/ImportTests/Fixtures/sample.kml
    - TripTrackerTests/ImportTests/Fixtures/sample.kmz
  modified:
    - TripTracker/TripTracker.entitlements
    - TripTracker/Models/PlaceEnums.swift
    - TripTracker/Models/SchemaV2.swift
    - TripTracker/App/TripTrackerApp.swift
    - TripTracker/Services/ImportService.swift
    - TripTrackerTests/Mocks/MockImportService.swift
decisions:
  - "Plan-less ModelContainer migration for SchemaV3 (no migrationPlan:) — prevents uncatchable Obj-C NSException with CloudKit per FitnessTracker playbook"
  - "ImportQueueManager uses nullable UserDefaults? to handle App Group unavailability gracefully — nil defaults means all queue operations are no-ops"
  - "sample.kmz created as real ZIP binary via zip -j — archived entry is doc.kml, verifiable via unzip -l"
  - "ImportQueueManagerTests marked TDD GREEN (implementation ships in this plan); URL/KML/Category stubs marked TDD RED (Plans 02/03 implement)"
metrics:
  duration: "~25 minutes"
  completed_date: "2026-05-29"
  tasks_completed: 3
  tasks_total: 3
  files_changed: 15
---

# Phase 04 Plan 01: Import Foundation — Schema, Contracts, Queue, and TDD RED Stubs

SchemaV3 frozen copy, App Group entitlement, typed ImportConfidence enum, ImportQueueManager FIFO queue, and five TDD RED test stubs with sample.kml/sample.kmz Wave 0 fixtures.

## Objective

Establish the Phase 4 foundation: stable contracts (schema, enums, service signatures) and App Group wiring that Plans 02 and 03 build against. Nyquist Wave 0 requirement: failing test stubs exist before any Plan 02/03 implementation.

## Tasks Completed

| Task | Name | Commit | Key Files |
|------|------|--------|-----------|
| 1 | App Group entitlement, .kmzImport, SchemaV3 | 5681516 | TripTracker.entitlements, PlaceEnums.swift, SchemaV3.swift, TripTrackerApp.swift, SchemaV2.swift |
| 2 | Refactor ImportService + build ImportQueueManager | 5a79c6f | ImportService.swift, ImportQueueManager.swift, MockImportService.swift |
| 3 | TDD RED stubs + sample.kml + sample.kmz fixtures | e11cc06 | 5 test files + 2 fixtures |

## What Was Built

**Task 1 — App Group + Schema:**
- `TripTracker.entitlements`: added `com.apple.security.application-groups` key with `group.lauterstar.TripTracker` (additive — four pre-existing keys unchanged)
- `PlaceEnums.swift`: added `case kmzImport` to `PlaceSourceKind` enum (raw value automatically "kmzImport")
- `SchemaV3.swift`: frozen copy of SchemaV2 with `Schema.Version(3, 0, 0)`, four `@Model` classes (SavedPlace/NationalPark/Trail/CompletionRecord) copied field-for-field, top-level typealiases pointing to SchemaV3
- `SchemaV2.swift`: removed now-superseded typealiases (replaced by SchemaV3.swift comment)
- `TripTrackerApp.swift`: changed `Schema(SchemaV2.models)` to `Schema(SchemaV3.models)` and `SchemaV2.SavedPlace.self` to `SchemaV3.SavedPlace.self` in test fallback; no `migrationPlan:` added anywhere

**Task 2 — Import Service + Queue:**
- `ImportService.swift`: replaced `confidence: Double` with `enum ImportConfidence: String, Sendable, CaseIterable` (three cases, `localizedLabel` computed property); added `coordinate: CLLocationCoordinate2D?` to `ImportedPlaceCandidate`; added `import CoreLocation`; no SwiftUI import
- `ImportQueueManager.swift`: `@Observable @MainActor final class` with injectable `UserDefaults?`; `dequeueFirst()`, `hasPending`, `enqueue(_:)`, `loadQueue()`/`saveQueue()` private helpers; `testSuiteName` property for test write-path parity; every dequeued string validated via `URL(string:)` (T-04-01-AG)
- `MockImportService.swift`: updated candidate construction to use `coordinate: nil, confidence: .high`

**Task 3 — TDD RED Stubs + Fixtures:**
- Five test files under `TripTrackerTests/ImportTests/` using `import Testing` and `@testable import TripTracker`
- `URLExtractionTests.swift`: references `URLExtractionService.extractPlaceName` and `classifyConfidence` (Plan 02 ships them)
- `ConfidenceClassificationTests.swift`: pure-function tests for high/medium/low confidence classification paths
- `KMLParserTests.swift`: references `KMZParser().parse(kmlData:)` with lon-first coordinate assertion (Pitfall 8)
- `KMLCategoryMappingTests.swift`: references `KMZCategoryMapper.map(styleUrl:category:)` (Plan 03)
- `ImportQueueManagerTests.swift`: FIFO queue and empty-dequeue-nil tests using isolated `UserDefaults(suiteName: UUID().uuidString)` — these are TDD GREEN against the Plan 01 implementation
- `sample.kml`: 3-Placemark KML with coordinates in lon,lat,alt order, ExtendedData Category, and a `#icon-restaurant-red` styleUrl for category mapping tests
- `sample.kmz`: real ZIP binary containing `doc.kml` (verified via `unzip -l`); Wave 0 fixture for Plan 03 KMZ parsing path

## Deviations from Plan

None — plan executed exactly as written.

## TDD Gate Compliance

This plan is type: tdd. The RED/GREEN split is:

- **TDD RED** (plans 02/03 make green): URLExtractionTests, ConfidenceClassificationTests, KMLParserTests, KMLCategoryMappingTests — all reference `URLExtractionService` and `KMZParser`/`KMZCategoryMapper` which do not yet exist
- **TDD GREEN** (plan 01 makes green): ImportQueueManagerTests — `ImportQueueManager` is shipped by this plan and the tests pass against it

Test commits:
- `test(04-01)` commit at e11cc06 (RED gate — stubs referencing unimplemented symbols)
- `feat(04-01)` commits at 5681516 and 5a79c6f (GREEN gate — implementation against which ImportQueueManagerTests pass)

## Known Stubs

None — no UI stubs or placeholder data. All contracts are concrete and complete for their scope. URLExtractionService and KMZParser/KMZCategoryMapper are intentional RED stubs for Plans 02/03, not incomplete stubs for this plan.

## Threat Flags

No new network endpoints, auth paths, or trust boundaries introduced beyond what the plan's threat model documents.

| Threat ID | Mitigated | Notes |
|-----------|-----------|-------|
| T-04-01-AG | Yes | `dequeueFirst()` validates every dequeued string via `URL(string:)` before returning |
| T-04-01-SCHEMA | Yes | Plan-less migration (no `migrationPlan:`) per FitnessTracker playbook |
| T-04-01-SC | Yes | Zero external packages installed in this plan |

## Self-Check: PASSED

All created files found on disk:
- TripTracker/Models/SchemaV3.swift: FOUND
- TripTracker/Services/ImportQueueManager.swift: FOUND
- TripTrackerTests/ImportTests/Fixtures/sample.kmz: FOUND
- .planning/phases/04-import-capture/04-01-SUMMARY.md: FOUND

All commits verified in git log:
- 5681516 (Task 1 — entitlement, enum case, SchemaV3): FOUND
- 5a79c6f (Task 2 — ImportService refactor, ImportQueueManager): FOUND
- e11cc06 (Task 3 — TDD RED stubs + fixtures): FOUND
