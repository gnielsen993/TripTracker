---
phase: 06-pre-launch-polish
plan: "01"
subsystem: backup-export
tags: [backup, json, swiftdata, codable, dto, settings]
dependency_graph:
  requires: [SchemaV4.swift, ImportBatchActor.swift, SettingsView.swift]
  provides: [BackupEnvelope.swift, BackupRestoreActor.swift, BackupDocument, SettingsView-export-wiring]
  affects: [TripTracker/Features/Settings/SettingsView.swift, TripTrackerTests/BackupTests/]
tech_stack:
  added: [Foundation.JSONEncoder, SwiftUI.fileExporter, SwiftUI.ShareLink, UniformTypeIdentifiers.UTType.json]
  patterns: [@ModelActor bulk-read, PBXFileSystemSynchronizedRootGroup auto-include, nonisolated Codable under -default-isolation=MainActor]
key_files:
  created:
    - TripTracker/Services/Backup/BackupEnvelope.swift
    - TripTracker/Services/Backup/BackupRestoreActor.swift
    - TripTrackerTests/BackupTests/BackupEnvelopeTests.swift
  modified:
    - TripTracker/Features/Settings/SettingsView.swift
decisions:
  - "ItineraryItems flattened in envelope.itineraryItems with planID UUID back-ref to avoid TripPlan<->ItineraryItem @Relationship encoding cycle"
  - "UTType.json (system-provided) used — no custom branded type for v1.0 (avoids Info.plist UTExportedTypeDeclarations)"
  - "ShareLink(item: fileURL) for share sheet + .fileExporter for Save-to-Files (URL-based ShareLink avoids FB11766691 Transferable bug)"
  - "nonisolated Codable conformance on BackupEnvelope per NPSDataActor.swift pattern (-default-isolation=MainActor)"
  - "BackupDocument: FileDocument wraps Data for .fileExporter path"
  - "restore(from:) placeholder throws schemaMismatch to keep restore tests RED/compiling for 06-02"
metrics:
  duration_seconds: ~1800
  completed_date: "2026-06-19"
  tasks_completed: 3
  files_created: 3
  files_modified: 1
---

# Phase 06 Plan 01: Backup Export — Summary

**One-liner:** Codable DTO layer (BackupEnvelope + per-type DTOs + BackupError + RestoreResult) with @ModelActor export to schemaVersion "4.0.0" JSON and ShareLink + fileExporter surfaces wired into SettingsView.

## What Was Built

### Task 1: BackupEnvelopeTests.swift (TDD RED — 7 tests)

Created `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift` with all 7 required tests:

- `testExportProducesValidJSON` (SETT-02) — export + decode, verify schemaVersion + counts
- `testRoundTrip` (SETT-02) — insert all types, export, decode, assert field equality
- `testParkFlagsContainNoMetadata` (D-02) — JSON key inspection, assert no NPS/trail metadata
- `testRestoreInsertsNewRecords` (SETT-03 — RED until 06-02)
- `testRestoreSkipsDuplicates` (SETT-03 — RED until 06-02)
- `testVersionMismatchThrows` (SETT-03 — RED until 06-02)
- `testDanglingPlanIDTolerated` (D-07 — RED until 06-02)

Container uses `Schema(SchemaV4.models)` exclusively (project memory: cross-version cast crash).
No `migrationPlan:` (FitnessTracker playbook).

### Task 2: BackupEnvelope.swift

Created `TripTracker/Services/Backup/BackupEnvelope.swift`:

- `struct BackupEnvelope: Codable, Sendable` with `schemaVersion`, `exportedAt`, 6 per-type arrays
- `SavedPlaceDTO`, `CompletionRecordDTO`, `TripPlanDTO`, `ItineraryItemDTO`, `ParkFlagDTO`, `TrailFlagDTO` — all `Codable, Sendable`
- `TripPlanDTO` has NO nested items array — `ItineraryItemDTO` carries `planID: UUID` back-ref (avoids @Relationship cycle)
- `ParkFlagDTO`: `parkCode`, `isVisited`, `visitedAt` only — no NPS metadata (D-02)
- `TrailFlagDTO`: `name`, `region`, `isCompleted`, `completedAt` only — no trail metadata (D-02)
- `enum BackupError: Error, LocalizedError` with `schemaMismatch(found:expected:)` + `errorDescription`
- `struct RestoreResult: Sendable` with 7 Int counters (default 0)
- Bidirectional converters: `init(_ model:)` on each DTO + `convenience init(from dto:)` on each @Model type
- `nonisolated` Codable conformance on BackupEnvelope (project pattern from NPSDataActor.swift)

### Task 3: BackupRestoreActor.swift + SettingsView export wiring

Created `TripTracker/Services/Backup/BackupRestoreActor.swift`:

- `@ModelActor actor BackupRestoreActor` — mirrors ImportBatchActor.swift pattern
- `func exportBackup() throws -> URL` — fetches all 6 record types via `FetchDescriptor`, builds BackupEnvelope, encodes with `JSONEncoder()` (ISO8601 date strategy), writes to `FileManager.default.temporaryDirectory`
- Parks: `.filter(\.isVisited).map(ParkFlagDTO.init)` (D-02)
- Trails: `.filter(\.isCompleted).map(TrailFlagDTO.init)` (D-02)
- `func restore(from data: Data) throws -> RestoreResult` — placeholder that throws `BackupError.schemaMismatch` so restore tests compile and stay RED for 06-02

Modified `TripTracker/Features/Settings/SettingsView.swift`:

- Replaced `Section("Backup")` placeholder (lines 86-89) with full export UI
- Export button triggers `Task { await prepareExport() }` with loading state
- `ShareLink(item: exportURL, preview: SharePreview(...))` for share sheet (D-08)
- `.fileExporter(isPresented: $isShowingExporter, document: exportDocument, contentType: .json)` for Save-to-Files (D-08)
- `BackupDocument: FileDocument` defined in the same file (wraps `Data`, `readableContentTypes: [.json]`)
- `@State` vars: `isShowingExporter`, `exportURL`, `exportDocument`, `exportErrorMessage`, `isExporting`
- All colors/spacing use `theme.*` tokens — no hardcoded values

## Success Criteria Check

- [x] BackupEnvelope + DTOs + BackupError + RestoreResult exist, fully decoupled from @Model, items flattened via planID
- [x] exportBackup() produces a schemaVersion "4.0.0" JSON file with all six types (parks/trails as flags only)
- [x] SettingsView Backup section offers Export via ShareLink + fileExporter using theme tokens
- [x] 3 of 7 backup tests green (export/round-trip/parkFlags); 4 restore tests RED and buildable for 06-02

## Deviations from Plan

None — plan executed exactly as written.

## Known Stubs

- `BackupRestoreActor.restore(from:)` — intentional placeholder that throws `BackupError.schemaMismatch`. This stub is by design (plan explicitly calls for it) and will be replaced by 06-02 with full merge-by-UUID restore logic. The 4 restore tests are intentionally RED until 06-02.

## Threat Flags

No new threat surface beyond what is documented in the plan's threat model (T-06-01, T-06-03, T-06-SC). All mitigations implemented:
- T-06-03: `ParkFlagDTO`/`TrailFlagDTO` verified to contain only stable-id + flag + date keys; `testParkFlagsContainNoMetadata` asserts forbidden keys are absent via raw JSON key inspection.

## Self-Check: PASSED

Files verified present:
- TripTrackerTests/BackupTests/BackupEnvelopeTests.swift: 7 @Test functions, Schema(SchemaV4.models) referenced, no migrationPlan
- TripTracker/Services/Backup/BackupEnvelope.swift: struct BackupEnvelope, case schemaMismatch, planID back-ref on ItineraryItemDTO
- TripTracker/Services/Backup/BackupRestoreActor.swift: @ModelActor actor BackupRestoreActor
- TripTracker/Features/Settings/SettingsView.swift: fileExporter + ShareLink present (7 references)

Commits verified:
- 945bdd6: test(06-01): add TDD RED backup envelope tests (7 tests)
- 2579a2a: feat(06-01): add BackupEnvelope DTOs BackupError RestoreResult converters
- 64006cf: feat(06-01): add BackupRestoreActor export path and SettingsView export wiring
