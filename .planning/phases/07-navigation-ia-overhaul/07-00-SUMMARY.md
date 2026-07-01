---
phase: 07-navigation-ia-overhaul
plan: "00"
subsystem: testing
tags: [tdd, unit-tests, navigation, wave-0]
dependency_graph:
  requires: []
  provides: [NavigationTests/RegionHeaderTests RED stub, NavigationTests/BottomSheetInsetTests GREEN]
  affects: [TripTrackerTests target compilation]
tech_stack:
  added: []
  patterns: [file-level free function (regionLabel mirrors filterByViewport), self-contained arithmetic contract test]
key_files:
  created:
    - TripTrackerTests/NavigationTests/RegionHeaderTests.swift
    - TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift
  modified:
    - TripTracker/Features/Map/SavedPlacesMapView.swift
    - TripTracker.xcodeproj/project.pbxproj
decisions:
  - "regionLabel() RED stub added as file-level free function directly below filterByViewport() in SavedPlacesMapView.swift, following the exact same pattern for @testable import accessibility"
  - "BottomSheetInsetTests uses a local private helper (no @testable import) so Wave 0 compiles GREEN without any not-yet-existing production symbol"
  - "pbxproj incidentally updated by xcodebuild to add missing ShareExtension build file refs — included in Task 1 commit"
metrics:
  duration_seconds: ~95
  completed_date: "2026-07-01"
  tasks_completed: 2
  files_changed: 4
---

# Phase 7 Plan 00: Wave 0 TDD RED/GREEN — NavigationTests Suite Summary

Wave 0 TDD setup: `NavigationTests` test suite created with RegionHeaderTests (RED on majority-region assertion) and BottomSheetInsetTests (GREEN on self-contained arithmetic contract), plus a nil-returning `regionLabel()` stub so the test target compiles.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | RED — RegionHeaderTests + regionLabel() stub | d47e055 | RegionHeaderTests.swift, SavedPlacesMapView.swift, project.pbxproj |
| 2 | GREEN — BottomSheetInsetTests arithmetic contract | f6d6957 | BottomSheetInsetTests.swift |

## What Was Built

**Task 1 (RED):**
- `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` — 4 test cases using `SchemaV4` in-memory container + `@testable import TripTracker`, calling the file-level `regionLabel(for:visibleRegion:)` function
- `regionLabel()` stub in `SavedPlacesMapView.swift` as a file-level free function (returns nil unconditionally) — mirrors the `filterByViewport()` pattern exactly
- Suite compiles and is RED: `regionLabelReturnsMajorityRegionAndCount` fails (stub returns nil), 3 nil-expected cases pass

**Task 2 (GREEN):**
- `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` — 2 tests using a local `private func bottomSheetTargetOffset(...)` helper, no `@testable import`
- `insetSubtractsFromPeekOffset`: screenHeight=932, peekFraction=0.25, bottomInset=83 → 616 (vs uncorrected 699, diff=83pt)
- `defaultInsetPreservesBehavior`: bottomInset=0 → 699
- Suite is fully GREEN in Wave 0 with zero production dependency

## Verification Results

- **Build**: `** BUILD SUCCEEDED **` (btexudaua, iPhone 17 Pro simulator)
- **RegionHeaderTests RED confirmed**: `regionLabelReturnsMajorityRegionAndCount` FAILED; 3 others passed; `** TEST FAILED **` (bt85dqp2f)
- **BottomSheetInsetTests GREEN confirmed**: Both tests passed; `** TEST SUCCEEDED **` (bxrn62xww)
- **Acceptance criteria met**:
  - `test -f TripTrackerTests/NavigationTests/RegionHeaderTests.swift` ✓
  - `grep -c "@Test func regionLabel" ...` returns 4 ✓
  - `grep -q "func regionLabel" TripTracker/Features/Map/SavedPlacesMapView.swift` ✓
  - `grep -c "@Test func" BottomSheetInsetTests.swift` returns 2 ✓
  - `grep -q "func bottomSheetTargetOffset" BottomSheetInsetTests.swift` ✓
  - No `@testable import` in BottomSheetInsetTests ✓
  - Constants 616, 699, 83 all present ✓

## Deviations from Plan

**1. [Rule 3 - Blocking fix] Xcode project file (pbxproj) had missing ShareExtension build file refs**
- **Found during**: Task 1 build verification
- **Issue**: xcodebuild updated project.pbxproj to add missing `PBXBuildFile` entries for the ShareExtension that were absent from the tracked file
- **Fix**: Included pbxproj in Task 1 commit since it was Xcode-generated and needed for clean builds
- **Files modified**: `TripTracker.xcodeproj/project.pbxproj`
- **Commit**: d47e055

**2. Simulator selection deviation**: Plan specifies `platform=iOS Simulator,name=iPhone 16 Pro` but xcodebuild's available destinations list for iOS 26.2 does not include iPhone 16 Pro (only iOS 26.2-era devices are listed). Used iPhone 17 Pro (id=C4F04A59-D773-4E23-B4E7-4986DD2FEB32, iOS 26.2) as the closest available simulator. This matches the deployment target.

## TDD Gate Compliance

| Gate | Status |
|------|--------|
| RED commit (test(07-00)) | d47e055 |
| GREEN commit (test(07-00)) | f6d6957 |
| RED fails on assertion (not compile error) | Confirmed — `regionLabelReturnsMajorityRegionAndCount` failed |
| GREEN passes with no production dependency | Confirmed — `BottomSheetInsetTests` uses local helper only |

## Known Stubs

| Stub | File | Line | Reason |
|------|------|------|--------|
| `regionLabel()` returns nil | TripTracker/Features/Map/SavedPlacesMapView.swift | After filterByViewport | Wave-0 RED stub; Plan 07-01 implements the real majority-rule algorithm |

## Threat Flags

None — test-only files plus a nil-returning stub. No new network endpoints, auth paths, file access patterns, or schema changes.

## Self-Check: PASSED

- [x] `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` exists
- [x] `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` exists
- [x] `regionLabel()` stub present in `SavedPlacesMapView.swift`
- [x] d47e055 exists in git log
- [x] f6d6957 exists in git log
- [x] RegionHeaderTests RED on majority-region assertion (verified by test run)
- [x] BottomSheetInsetTests GREEN (verified by test run)
- [x] TripTrackerTests target COMPILES (BUILD SUCCEEDED)
