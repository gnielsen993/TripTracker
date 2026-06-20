---
phase: 6
slug: pre-launch-polish
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-06-19
---

# Phase 6 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`) — established across all phases |
| **Config file** | Xcode project test target; no separate config file |
| **Quick run command** | `swift test --filter BackupEnvelopeTests` (or `Cmd+U` on the test class in Xcode) |
| **Full suite command** | `Cmd+U` (full test suite in Xcode) |
| **Estimated runtime** | ~5 seconds (backup tests are pure in-memory) |

---

## Sampling Rate

- **After every task commit:** Run `swift test --filter BackupEnvelopeTests`
- **After every plan wave:** Run the full suite (all existing + new backup tests)
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** ~5 seconds (quick), full suite within Xcode build time

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 06-01-xx | 01 | 1 | SETT-02 | — | Export emits valid JSON, `schemaVersion: "4.0.0"`, correct per-type arrays | unit | `swift test --filter BackupEnvelopeTests/testExportProducesValidJSON` | ❌ W0 | ⬜ pending |
| 06-01-xx | 01 | 1 | SETT-02 | — | Round-trip: decode envelope, counts match inserted models | unit | `swift test --filter BackupEnvelopeTests/testRoundTrip` | ❌ W0 | ⬜ pending |
| 06-01-xx | 01 | 1 | D-02 | — | Park/trail entries carry visited/completed flags + date only; no NPS/bundled metadata fields serialized | unit | `swift test --filter BackupEnvelopeTests/testParkFlagsContainNoMetadata` | ❌ W0 | ⬜ pending |
| 06-02-xx | 02 | 2 | SETT-03 | — | Import with matching schemaVersion inserts new records | unit | `swift test --filter BackupEnvelopeTests/testRestoreInsertsNewRecords` | ❌ W0 | ⬜ pending |
| 06-02-xx | 02 | 2 | SETT-03 | — | Import with UUID collision skips duplicate, no double-insert | unit | `swift test --filter BackupEnvelopeTests/testRestoreSkipsDuplicates` | ❌ W0 | ⬜ pending |
| 06-02-xx | 02 | 2 | SETT-03 | T-06 | Import with mismatched schemaVersion throws `BackupError.schemaMismatch` (no partial write) | unit | `swift test --filter BackupEnvelopeTests/testVersionMismatchThrows` | ❌ W0 | ⬜ pending |
| 06-02-xx | 02 | 2 | SETT-03 / D-07 | — | Import with dangling `ItineraryItem.planID` succeeds (tolerance) | unit | `swift test --filter BackupEnvelopeTests/testDanglingPlanIDTolerated` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*
*Task IDs are placeholders (`xx`) — the planner/executor assign concrete task numbers; the requirement→test mapping is the binding contract.*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/BackupTests/BackupEnvelopeTests.swift` — 7 tests covering SETT-02, SETT-03, D-02, D-07
- [ ] No framework install needed — Swift Testing already wired

**Critical container constraint (project memory):** every in-memory container in backup tests MUST use `Schema(SchemaV4.models)` — never a lower schema version (full-bundle cast crash), never pass `migrationPlan:`.

```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)    // ALWAYS SchemaV4
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| CloudKit Dev→Prod schema promotion (records do not transfer) | Success Criterion 2 | Requires CloudKit Console + Apple Developer account; cannot be automated | Follow `LAUNCH-RUNBOOK.md` Dev→Prod section; deploy schema before any TestFlight upload |
| 2-device iCloud sync test (save on A appears on B ≤30s; edits/deletions propagate both ways) | Success Criterion 3 | Requires two physical devices + iCloud accounts on stable Wi-Fi | Follow `LAUNCH-RUNBOOK.md` 2-device test section |
| 500+ pin map renders/scrolls at 60fps, no jank | Success Criterion 4 | Requires Instruments / on-device profiling | Run DEBUG seed generator (500+ pins), profile scroll/zoom per runbook |
| Export → Save to Files → re-import on fresh install restores all data | SETT-02, SETT-03 | End-to-end share sheet + Files UI is human-driven | Manual export, fresh install, fileImporter restore; verify counts |
| App Review pre-flight (privacy manifest present, permission strings match copy, no private API, thin share extension) | Success Criterion 5 | Human checklist audit | Walk App Review pre-flight checklist artifact |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 10s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
