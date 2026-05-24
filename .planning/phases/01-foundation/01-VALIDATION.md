---
phase: 1
slug: foundation
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-05-23
---

# Phase 1 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (already bootstrapped in `TripTrackerTests.swift`) |
| **Config file** | None — Swift Testing is zero-config in Xcode 16 |
| **Quick run command** | `xcodebuild build -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| **Estimated runtime** | ~60 seconds |

---

## Sampling Rate

- **After every task commit:** Run `xcodebuild build -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'`
- **After every plan wave:** Run `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'`
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** 60 seconds (build); 120 seconds (full test suite)

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| SchemaV1 container init | 01 | 1 | FOUND-01 | — | ModelContainer initializes without crash; no CloudKit-incompatible attributes | unit | `xcodebuild test -scheme TripTracker ...` | ❌ W0 | ⬜ pending |
| SavedPlace round-trip | 01 | 1 | FOUND-01 | — | Insert → fetch → all fields match in in-memory context | unit | `xcodebuild test -scheme TripTracker ...` | ❌ W0 | ⬜ pending |
| SIWA credential state | 02 | 1 | FOUND-02 | — | authorized / revoked / notFound paths clear/preserve stored user ID correctly | unit | `xcodebuild test -scheme TripTracker ...` | ❌ W0 | ⬜ pending |
| SyncStatusManager states | 02 | 1 | FOUND-04 | — | notSignedIn / iCloudUnavailable / synced / nil transitions are correct | unit | `xcodebuild test -scheme TripTracker ...` | ❌ W0 | ⬜ pending |
| Mock protocol compilation | 03 | 2 | FOUND-05 | — | MockPlaceLookupService / MockImportService / MockPlannerEngine compile and satisfy protocols | unit (compilation) | `xcodebuild build -scheme TripTracker ...` | ❌ W0 | ⬜ pending |
| Cross-device CloudKit sync | — | Manual | FOUND-03 | — | Place saved on Device A appears on Device B within 30s on Wi-Fi | manual | See Manual Verifications table | N/A | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` — stubs for FOUND-01 (in-memory round-trip)
- [ ] `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` — stubs for FOUND-04
- [ ] `TripTrackerTests/FoundationTests/SIWAFlowTests.swift` — stubs for FOUND-02 credential state logic
- [ ] `TripTrackerTests/Mocks/MockPlaceLookupService.swift` — covers FOUND-05
- [ ] `TripTrackerTests/Mocks/MockImportService.swift` — covers FOUND-05
- [ ] `TripTrackerTests/Mocks/MockPlannerEngine.swift` — covers FOUND-05

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Cross-device CloudKit sync: place saved on Device A appears on Device B | FOUND-03 | Requires two real devices on the same iCloud account; cannot be simulated in unit tests | 1. Install app on two devices signed into same iCloud. 2. Save a place on Device A. 3. Wait up to 30s on stable Wi-Fi. 4. Confirm place appears on Device B. |
| CKAccountChanged notification fires when iCloud sign-out state changes | FOUND-04 | iOS Simulator may not reliably deliver CKAccountChanged for iCloud Settings changes | Test on real device: sign out of iCloud in Settings, verify "iCloud unavailable" banner appears within 5s. |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 120s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
