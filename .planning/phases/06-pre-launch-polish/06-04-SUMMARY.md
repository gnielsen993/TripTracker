---
phase: 06-pre-launch-polish
plan: "04"
subsystem: debug-tooling-privacy
tags: [debug, seed, performance, privacy-manifest, app-review, settings]
dependency_graph:
  requires: [SchemaV4.swift, ImportBatchActor.swift, SettingsView.swift]
  provides: [SeedGenerator.swift, SettingsView-developer-section, PrivacyInfo.xcprivacy]
  affects: [TripTracker/Features/Settings/SettingsView.swift]
tech_stack:
  added: [PrivacyInfo.xcprivacy, "#if DEBUG @ModelActor"]
  patterns: [DEBUG-gated tooling compiled out of Release, required-reason API manifest, synchronized-file-group auto-include]
key_files:
  created:
    - TripTracker/Debug/SeedGenerator.swift
    - TripTracker/PrivacyInfo.xcprivacy
  modified:
    - TripTracker/Features/Settings/SettingsView.swift
decisions:
  - "SeedGenerator entirely wrapped in #if DEBUG (file-level) so the type does not exist in Release, not merely stubbed (T-06-10)"
  - "500 places spread across 5 regions with +/-0.45 deg lat/lon jitter, cycling PlaceType.allCases; single terminal try modelContext.save() (Pitfall 7)"
  - "Developer section in SettingsView is #if DEBUG-gated; verified Release build compiles with both the section and SeedGenerator excluded"
  - "PrivacyInfo.xcprivacy declares only the two in-use required-reason APIs (UserDefaults CA92.1, FileTimestamp 3B52.1); NSPrivacyTracking false; no SystemBootTime/DiskSpace (D-13, T-06-11)"
  - "Manifest auto-included in the TripTracker app target via the PBXFileSystemSynchronizedRootGroup; ShareExtension is a regular (non-synchronized) group so its target membership is a manual Xcode step left to the human verifier per plan scope"
metrics:
  completed_date: "2026-06-19"
  tasks_completed: 3
  files_created: 2
  files_modified: 1
  execution_mode: "sequential inline (orchestrator; consistent with 06-02 fallback)"
  human_checkpoint: "approved"
---

# Phase 06 Plan 04: Perf Seed Generator + Privacy Manifest — Summary

**One-liner:** A `#if DEBUG`-only `@ModelActor SeedGenerator` that inserts 500 synthetic places across 5 regions (reachable from a Debug-only Settings "Developer" section, compiled out of Release) plus a valid `PrivacyInfo.xcprivacy` declaring the two in-use required-reason APIs with no tracking. Human checkpoint approved.

## What Was Built

### Task 1: DEBUG SeedGenerator + Settings Developer section

Created `TripTracker/Debug/SeedGenerator.swift`:
- Entire file wrapped in `#if DEBUG ... #endif` — the type does not exist in Release (T-06-10).
- `@ModelActor actor SeedGenerator` with `func seed500Places() throws`: loops `0..<500`, spreads across 5 `SeedRegion` anchors (Southern Utah, Pacific Northwest, Colorado Rockies, Southwest Texas, Montana) with ±0.45° lat/lon jitter, cycles `PlaceType.allCases`, constructs `SavedPlace(name: "Test Place \(i+1)", …, region:/locality: region.name, notes: "DEBUG seed #\(i+1)")`, `modelContext.insert(place)`, then the mandatory `// REQUIRED:` comment + `try modelContext.save()` (no `try?`).

Modified `TripTracker/Features/Settings/SettingsView.swift`:
- Added a `#if DEBUG Section("Developer") { … } #endif` block after the About section with a "Seed 500 Test Places" button running `Task { let seeder = SeedGenerator(modelContainer: modelContext.container); try? await seeder.seed500Places() }`.
- Theme tokens only (`theme.colors.accent`, `listRowBackground(theme.colors.surface)`, `listRowInsets`) — no hard-coded values.

### Task 2: PrivacyInfo.xcprivacy

Created `TripTracker/PrivacyInfo.xcprivacy` (RESEARCH template verbatim):
- `NSPrivacyAccessedAPICategoryUserDefaults` → `CA92.1` (@AppStorage in ThemeManager/SyncStatusManager + App Group UserDefaults in ImportQueueManager).
- `NSPrivacyAccessedAPICategoryFileTimestamp` → `3B52.1` (FileManager temp-file write in BackupRestoreActor).
- `NSPrivacyTracking` false; empty `NSPrivacyTrackingDomains` and `NSPrivacyCollectedDataTypes`.
- No `SystemBootTime` / `DiskSpace` categories. `plutil -lint` → OK.

### Task 3: Human-verify checkpoint — APPROVED

User confirmed: Developer section appears in Debug only, 500+ pins render at ~60fps, and acknowledged the ShareExtension manifest target-membership step.

## Success Criteria Check

- [x] DEBUG-only SeedGenerator inserts 500+ synthetic places, reachable from a `#if DEBUG` Settings Developer section, absent in Release (Release build verified to compile with both excluded)
- [x] PrivacyInfo.xcprivacy is valid, declares the two in-use required-reason APIs, no tracking; included in the app target (build copies it into `TripTracker.app`)
- [x] Human verifier confirmed Debug-only gating + 60fps at 500+ pins

## Deviations from Plan

- **Execution mode:** Ran inline by the orchestrator (same fallback as 06-02; the spawned executor path was unreliable this session). Tasks committed atomically on the main tree.
- **No deviations in task content** — plan executed as written.

## Open Follow-Up (flagged for human, per plan scope)

- **ShareExtension manifest membership:** `TripTrackerShareExtension/` is a regular (non-synchronized) group, so `PrivacyInfo.xcprivacy` is NOT auto-added to the extension target. Apple expects each bundle that uses a required-reason API (the extension uses App Group UserDefaults → CA92.1) to ship a privacy manifest. Add `PrivacyInfo.xcprivacy` to the `TripTrackerShareExtension` target's Copy Bundle Resources (or place a copy in the extension folder) before App Store submission. Tracked in `docs/APP-REVIEW-CHECKLIST.md`.

## Threat Flags

- **T-06-10 (seed in Release):** mitigated — file-level `#if DEBUG`; Release build compiles with SeedGenerator + Developer section excluded.
- **T-06-11 (inaccurate manifest):** mitigated — declares exactly the two verified required-reason APIs, no over/under-declaration.
- **T-06-SC:** no packages installed.

## Self-Check: PASSED

Files verified present:
- TripTracker/Debug/SeedGenerator.swift: `#if DEBUG` (3), `@ModelActor` (2), `try modelContext.save()` (2)
- TripTracker/Features/Settings/SettingsView.swift: `Section("Developer")` (1)
- TripTracker/PrivacyInfo.xcprivacy: `NSPrivacyAccessedAPICategoryUserDefaults` (1), `CA92.1` (1), `3B52.1` (1), no SystemBootTime/DiskSpace; `plutil -lint` OK

Builds verified: Debug build SUCCEEDED (SeedGenerator compiled, PrivacyInfo copied to bundle); Release simulator build SUCCEEDED (gated code excluded).

Commits verified:
- baaf0d7: feat(06-04): DEBUG-only SeedGenerator + Settings Developer section
- 2392348: feat(06-04): add PrivacyInfo.xcprivacy required-reason manifest
