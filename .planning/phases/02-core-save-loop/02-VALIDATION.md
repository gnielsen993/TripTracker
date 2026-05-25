---
phase: 2
slug: core-save-loop
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-05-25
---

# Phase 2 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`), Xcode 26 |
| **Config file** | None — uses Xcode test target configuration |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,OS=26.2,name=iPhone 16 Pro' -only-testing:TripTrackerTests/CoreSaveLoopTests 2>&1 \| grep -E "PASS\|FAIL\|error"` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,OS=26.2,name=iPhone 16 Pro' 2>&1 \| grep -E "PASS\|FAIL\|error"` |
| **Estimated runtime** | ~30–60 seconds (unit + integration, no UI tests) |

---

## Sampling Rate

- **After every task commit:** Run `CoreSaveLoopTests/DuplicateDetectionTests` + `CoreSaveLoopTests/FilterStateTests` (< 10s combined)
- **After every plan wave:** Run full `TripTrackerTests/CoreSaveLoopTests` group
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** 60 seconds

---

## Per-Task Verification Map

| Req ID | Behavior | Test Type | Automated Command | File Exists | Status |
|--------|----------|-----------|-------------------|-------------|--------|
| PLACE-07 | Duplicate detected within 500m | unit | `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests` | ❌ Wave 0 | ⬜ pending |
| PLACE-01 | Save flow inserts SavedPlace into context | integration | `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests` | ❌ Wave 0 | ⬜ pending |
| MAP-03/04 | FilterState predicate builds correctly | unit | `TripTrackerTests/CoreSaveLoopTests/FilterStateTests` | ❌ Wave 0 | ⬜ pending |
| PLACE-05 | @Bindable edit persists to context | integration | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests` | ❌ Wave 0 | ⬜ pending |
| PLACE-06 | Delete removes from context | integration | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests` | ❌ Wave 0 | ⬜ pending |
| MAP-01 | @Query returns all SavedPlace records | persistence | `TripTrackerTests/CoreSaveLoopTests/FilterStateTests` | ❌ Wave 0 | ⬜ pending |
| MAP-05 | Marker tint correct per visited/want-to-go status | manual-only | — | Requires device/sim | ⬜ pending |
| MAP-06 | Pin tap → selection binding → peek card shown | manual-only | — | Requires device/sim | ⬜ pending |
| MAP-08 | No custom Annotation used (Marker-only) | code review | `grep -r "Annotation" TripTracker/Features/Map/` | static | ⬜ pending |
| SETT-01 | ThemeManager preset change re-themes without restart | unit | Existing ThemeManager tests (Phase 1) | ✅ existing | ⬜ pending |
| SETT-04/05 | Location copy in Info.plist; no always-on key | manual-only | Verify `NSLocationWhenInUseUsageDescription` string | string check | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` — stubs for PLACE-07 (distance calculation, 500m threshold, boundary cases)
- [ ] `TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift` — stubs for MAP-01, MAP-03, MAP-04 (predicate building with rawValue pattern, type + priority + visited combinations)
- [ ] `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` — stubs for PLACE-01 (save flow against in-memory ModelContainer)
- [ ] `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` — stubs for PLACE-05, PLACE-06 (@Bindable edit persistence, delete from context)

Wave 0 must run before any Wave 1 implementation begins.

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Marker tint color (visited vs want-to-go) | MAP-05 | SwiftUI Map rendering not testable in Swift Testing | Run on simulator, confirm accent tint for want-to-go, success tint for visited |
| Pin tap → peek card | MAP-06 | MapReader selection binding requires live Map | Run on simulator, tap a pin, confirm peek card appears above bottom sheet |
| Viewport filter updates on camera change | MAP-02 | onMapCameraChange requires live Map gesture | Pan to a region, confirm bottom sheet list updates to visible pins only |
| Location permission copy | SETT-04 | Requires device permission dialog | Tap "Use Current Location", confirm system dialog uses "used for nearby places and local trip planning" copy |
| Background location NOT requested | SETT-05 | Requires Info.plist audit | Verify `NSLocationAlwaysAndWhenInUseUsageDescription` key is absent from Info.plist |
| Bottom sheet drag gesture coexists with map | MAP-01 | Gesture conflict cannot be unit tested | Drag sheet from peek to full while map is live, confirm map still pans |

---

## Validation Sign-Off

- [ ] All tasks have automated verify or Wave 0 stub dependency
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING (❌) references
- [ ] No watch-mode flags in any test command
- [ ] Feedback latency < 60s for quick run
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
