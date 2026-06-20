---
phase: 06-pre-launch-polish
plan: "02"
subsystem: backup-restore
tags: [backup, restore, json, swiftdata, modelactor, fileimporter, settings]
dependency_graph:
  requires: [BackupEnvelope.swift, BackupRestoreActor.swift, SettingsView.swift, KMZImportReviewView.swift, ImportBatchActor.swift]
  provides: [BackupRestoreActor.restore, BackupRestoreView.swift, SettingsView-restore-wiring]
  affects: [TripTracker/Features/Settings/SettingsView.swift, TripTracker/Services/Backup/BackupRestoreActor.swift]
tech_stack:
  added: [Foundation.JSONDecoder, SwiftUI.fileImporter, SwiftUI.sheet, startAccessingSecurityScopedResource]
  patterns: [@ModelActor merge-by-UUID, exact-version guard before write, security-scoped Data handoff on @MainActor, nonisolated DTO converters under -default-isolation=MainActor]
key_files:
  created:
    - TripTracker/Features/Settings/BackupRestoreView.swift
  modified:
    - TripTracker/Services/Backup/BackupRestoreActor.swift
    - TripTracker/Features/Settings/SettingsView.swift
decisions:
  - "restore(from:) decodes then guards schemaVersion == 4.0.0 BEFORE any modelContext.insert — a mismatch leaves zero writes (D-04, no partial apply)"
  - "Merge-by-UUID via pre-fetched id Sets (O(1) dedup): existing ids skipped, absent ids inserted (D-05, D-06 — id-match only, no proximity dedup)"
  - "TripPlans inserted first into a [UUID: TripPlan] map; ItineraryItem.plan wired from that map, left nil when planID dangles (D-07)"
  - "Park flags keyed by parkCode; trail flags keyed by name+region via a US-unit-separator composite key — update EXISTING records only, never insert (D-02)"
  - "Inline converter calls (SavedPlace(from: dto)) instead of .map(Type.init) to avoid the @MainActor function-value isolation error that broke 06-01"
  - "BackupRestoreView owns envelope decode (do/catch) so a malformed file surfaces a readable error, never a crash (T-06-04)"
  - "Security-scoped Data read on @MainActor inside startAccessing/defer stopAccessing in SettingsView; only Data crosses the actor boundary, never the URL (Pitfall 2, T-06-06)"
metrics:
  duration_seconds: ~2400
  completed_date: "2026-06-19"
  tasks_completed: 2
  files_created: 1
  files_modified: 2
  execution_mode: "sequential inline (orchestrator fallback — spawned executor lacked Bash twice)"
---

# Phase 06 Plan 02: Backup Restore — Summary

**One-liner:** `BackupRestoreActor.restore(from:)` does version-guard-then-merge-by-UUID with dangling-ref tolerance and park/trail flag application, plus a `BackupRestoreView` confirm→apply→summary sheet wired into Settings via a security-scoped `.fileImporter`. All 7 `BackupEnvelopeTests` are green and the backup round-trip is complete.

## What Was Built

### Task 1: BackupRestoreActor.restore — version guard + merge-by-UUID + flags

Replaced the 06-01 placeholder in `TripTracker/Services/Backup/BackupRestoreActor.swift`:

- `JSONDecoder().decode(BackupEnvelope.self, from: data)` then an exact `schemaVersion == "4.0.0"` guard that throws `BackupError.schemaMismatch(found:expected:)` **before any insert** — a wrong-version file writes nothing (D-04, T-06-02/T-06-05).
- Pre-fetches existing id `Set`s for `SavedPlace`, `CompletionRecord`, `TripPlan`, `ItineraryItem` for O(1) merge dedup.
- SavedPlaces: insert absent ids, skip present ids (counts `placesInserted` / `placesSkipped`).
- CompletionRecords: skip existing ids; dangling `entityID` tolerated (D-07).
- TripPlans inserted first into `[UUID: TripPlan]`; ItineraryItems wire `item.plan = insertedPlans[dto.planID]` (nil when dangling — D-07).
- Park flags applied to existing `NationalPark` by `parkCode`; trail flags to existing `Trail` by `name`+`region` composite key. No new park/trail records created (D-02).
- Terminal `try modelContext.save()` (no `try?`) — background ModelActor contexts do not autosave (Pitfall 7).

### Task 2: BackupRestoreView + SettingsView restore wiring

Created `TripTracker/Features/Settings/BackupRestoreView.swift` (mirrors KMZImportReviewView shell):

- Accepts raw `data: Data` + `onDismiss`; `@Environment(\.theme)` + `@Environment(\.modelContext)`.
- CONFIRM screen: decodes the envelope on `.task`, lists per-type counts (omits empty types), "Restore" button with `ProgressView` + `isRestoring` guard.
- APPLY: constructs `BackupRestoreActor(modelContainer: modelContext.container)`, `try await actor.restore(from: data)`, `defer { isRestoring = false }`.
- RESULT screen: a one-sentence summary built from `RestoreResult` ("Imported 42 places, skipped 8 duplicates, 3 trips.").
- ERROR: decode failure and `BackupError` surfaced in `theme.colors.warning` — malformed files never crash (T-06-04).
- NavigationStack + `.scrollContentBackground(.hidden)` + `theme.colors.background`; theme tokens only; no `role: .destructive`.

Modified `TripTracker/Features/Settings/SettingsView.swift`:

- "Restore from Backup…" button in the Backup section sets `isShowingImporter = true`.
- `.fileImporter(isPresented:allowedContentTypes: [.json])` on the List. In the success closure: `url.startAccessingSecurityScopedResource()` with `defer { stopAccessing }`, read `Data(contentsOf: url)` **while the scope is open** on @MainActor, then present `BackupRestoreView` via `.sheet` passing the `Data` — the URL never crosses the actor boundary (Pitfall 2, T-06-06).
- New `@State`: `isShowingImporter`, `pendingRestoreData: Data?`, `isShowingRestoreSheet`, `restoreErrorMessage`.

## Success Criteria Check

- [x] `restore(from:)` merges by UUID, guards version before any write, tolerates dangling refs, applies park/trail flags, saves explicitly
- [x] A wrong-version file is rejected with zero writes (no partial apply) — `testVersionMismatchThrows` green
- [x] SettingsView restore flow: fileImporter → secure Data handoff → confirm → apply → result summary, theme-tokened
- [x] All 7 `BackupEnvelopeTests` green (`** TEST SUCCEEDED **` on iPhone 17 simulator, iOS 26.2)
- [x] Full app target builds under Swift 6 strict concurrency

## Deviations from Plan

- **Execution mode:** Ran as **sequential inline execution by the orchestrator**, not a spawned `gsd-executor` subagent. Two consecutive background executor agents halted immediately reporting no Bash access (1 tool use each, zero commits, no worktree). Rather than spawn a third doomed agent, the orchestrator fell back to the workflow's supported sequential inline path and executed the plan directly on the main working tree. Tracking files (STATE/ROADMAP) are therefore updated by the orchestrator centrally, consistent with the rest of the phase.
- **Converter call style:** Used inline `SavedPlace(from: dto)` calls rather than `.map(SavedPlace.init(from:))`. Function-value conversion of the `@MainActor`-defaulted model inits would reproduce the exact isolation error that broke 06-01's build; inline calls compile cleanly inside the `@ModelActor`.

## Threat Flags

All threat-model mitigations from the plan implemented:
- **T-06-02 / T-06-05 (version spoof / partial write):** exact-match guard precedes all inserts; single terminal save; `testVersionMismatchThrows` asserts zero records after a 3.0.0 file.
- **T-06-04 (malformed file DoS):** decode wrapped in BackupRestoreView do/catch → readable error, no crash.
- **T-06-06 (security-scoped handoff):** Data read on @MainActor inside the scope; only `Data` crosses to the actor.
- **T-06-07 (dangling refs):** accepted by design (D-07); `testDanglingPlanIDTolerated` green.
- **T-06-SC:** no packages installed — Foundation/SwiftUI/SwiftData only.

## Self-Check: PASSED

Files verified present:
- TripTracker/Services/Backup/BackupRestoreActor.swift: `restore(from:)` with schemaVersion guard before inserts, `try modelContext.save()` (count 2), `schemaMismatch` (count 3)
- TripTracker/Features/Settings/BackupRestoreView.swift: confirm + result + error sections; `RestoreResult` / `restore(from:` references (count 5)
- TripTracker/Features/Settings/SettingsView.swift: `fileImporter` (1), `startAccessingSecurityScopedResource` (1)

Build + tests verified: `xcodebuild test ... -only-testing:TripTrackerTests/BackupTests` → `** TEST SUCCEEDED **` (all 7 tests).

Commits verified:
- b5884ca: feat(06-02): implement BackupRestoreActor.restore merge-by-UUID
- c2e9654: feat(06-02): restore UI — confirm counts, apply, result summary
