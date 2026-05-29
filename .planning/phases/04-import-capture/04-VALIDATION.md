---
phase: 4
slug: import-capture
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-05-29
---

# Phase 4 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`) |
| **Config file** | None — uses Xcode test target directly |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |
| **Full suite command** | Same — all test groups run under `TripTrackerTests` scheme |
| **Estimated runtime** | ~30 seconds on simulator |

---

## Sampling Rate

- **After every task commit:** Run full `TripTrackerTests` scheme (< 30 sec)
- **After every plan wave:** Full suite green
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** 30 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 04-01-01 | 01 | 0 | IMPORT-01, IMPORT-05 | T-share-ext | Extension writes only to App Group container; no SwiftData access | manual | — | ❌ W0 | ⬜ pending |
| 04-01-02 | 01 | 0 | IMPORT-02, IMPORT-03 | — | N/A | unit | `xcodebuild test ... -only-testing:TripTrackerTests/URLExtractionTests` | ❌ W0 | ⬜ pending |
| 04-01-03 | 01 | 0 | IMPORT-03 | — | N/A | unit | `xcodebuild test ... -only-testing:TripTrackerTests/ConfidenceClassificationTests` | ❌ W0 | ⬜ pending |
| 04-01-04 | 01 | 0 | IMPORT-06 | path-traversal | KML filename validated; no `..` or leading `/` | unit | `xcodebuild test ... -only-testing:TripTrackerTests/KMLParserTests` | ❌ W0 | ⬜ pending |
| 04-01-05 | 01 | 0 | IMPORT-06 | coordinate injection | lat ∈ [-90,90], lon ∈ [-180,180] validated | unit | `xcodebuild test ... -only-testing:TripTrackerTests/KMLCategoryMappingTests` | ❌ W0 | ⬜ pending |
| 04-01-06 | 01 | 0 | IMPORT-05 | App Group poisoning | URL strings validated before use | unit | `xcodebuild test ... -only-testing:TripTrackerTests/ImportQueueManagerTests` | ❌ W0 | ⬜ pending |
| 04-02-xx | later | 1+ | IMPORT-07 | — | N/A | unit | `xcodebuild test ... -only-testing:TripTrackerTests/DuplicateDetectionTests` | ✅ | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/ImportTests/URLExtractionTests.swift` — stubs for IMPORT-02 (NLTagger + mock geocoding)
- [ ] `TripTrackerTests/ImportTests/ConfidenceClassificationTests.swift` — stubs for IMPORT-03
- [ ] `TripTrackerTests/ImportTests/KMLParserTests.swift` — stubs for IMPORT-06 (requires KML fixture)
- [ ] `TripTrackerTests/ImportTests/KMLCategoryMappingTests.swift` — stubs for IMPORT-06 category mapping
- [ ] `TripTrackerTests/ImportTests/ImportQueueManagerTests.swift` — stubs for IMPORT-05
- [ ] `TripTrackerTests/ImportTests/Fixtures/sample.kml` — representative Google Maps KML export fixture
- [ ] `TripTrackerTests/ImportTests/Fixtures/sample.kmz` — real Google Maps KMZ export for ZIP decompression validation
- [ ] Human-verify checkpoint: KMZ DEFLATE decompression via `NSData.decompressed(using: .zlib)` works with a real Google Maps KMZ export (Assumption A2 — may require adding ZIPFoundation)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Share Extension appears in iOS share sheet for a URL | IMPORT-01 | Share sheet integration cannot be tested via xcodebuild unit tests | 1. Build + install on simulator or device. 2. Open Safari, navigate to any URL. 3. Tap Share. 4. Confirm TripTracker extension appears in the share sheet. |
| Import confirmation sheet launches immediately on foreground | IMPORT-04 (UX) | Sheet timing requires live app foreground transition | 1. Share a TikTok URL. 2. Switch to TripTracker. 3. Confirm sheet opens immediately with loading indicator. 4. Confirm result fills in after extraction completes. |
| User confirmation required before save | IMPORT-04 | No save fires without explicit user tap | 1. Share a URL with high-confidence result. 2. Close the sheet without tapping Save. 3. Confirm place is NOT saved (check Places list). |
| LPMetadataProvider returns useful og:title from real TikTok URL | IMPORT-02 | TikTok behavior empirically unknown (Assumption A1) | Test with 3 real TikTok travel video URLs; capture title output; verify NLTagger confidence >= .medium for at least 1 |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 30s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
