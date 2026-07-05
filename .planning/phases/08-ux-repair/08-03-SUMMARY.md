---
phase: 08-ux-repair
plan: 03
subsystem: passport-sheet-and-globe
tags: [bottom-sheet, drag-gesture, snap-logic, globe-reframe, tdd, ux-repair]
dependency_graph:
  requires: [08-02]
  provides: [grabbable-sheet-header, dragOffset-aware-snap, globe-reframe-on-tab-entry]
  affects: [TrackingView, TrackingViewModel, BottomSheetView, TrackingMapView, GlobeOverlayCoordinator]
tech_stack:
  added: []
  patterns:
    - "Free function extraction for testable snap logic (bottomSheetSnapState)"
    - "contentShape(Rectangle()) on a ≥44pt container for drag hit target enlargement"
    - "frameToken Int counter for UIViewRepresentable selective setRegion calls"
    - "Coordinator-stored lastFrameToken to detect changes across SwiftUI redraws"
key_files:
  created: []
  modified:
    - TripTracker/Features/Map/BottomSheetView.swift
    - TripTracker/Features/Tracking/TrackingView.swift
    - TripTracker/Features/Tracking/TrackingViewModel.swift
    - TripTracker/Features/Tracking/TrackingMapView.swift
    - TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift
    - TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift
decisions:
  - "bottomSheetSnapState() extracted as a free function (same pattern as bottomSheetTargetOffset) so tests and body share one contract"
  - "DragGesture on a ≥44pt VStack header container via .contentShape(Rectangle()), not the Capsule only — respects Pitfall 4 (not on ScrollView)"
  - "frameToken Int counter + coordinator lastFrameToken: avoids Pitfall 1 (unconditional setRegion every redraw) while still enabling explicit re-frame on tab entry"
  - "requestGlobeReframe() called from both .task (initial load) and .onAppear (tab re-entry) — double trigger on first appear is harmless"
  - "visitedRegion priority: polygon bounding box → park annotation bounding box → continental US default"
metrics:
  duration: "~25 minutes"
  completed_date: "2026-07-04"
  tasks: 2
  files_modified: 6
---

# Phase 8 Plan 3: Passport Sheet & Globe Re-frame Summary

**One-liner:** dragOffset-aware snap via extracted pure helper + ≥44pt contentShape header + globe token-based re-frame on tab entry.

## What Was Built

### Task 1: Grabbable header drag target + dragOffset-aware snap

The Passport bottom sheet had two independent bugs that together made it impossible to open with a normal slow drag:

**Bug 1 (hit area too small):** The `DragGesture` was attached only to the 36×4pt `Capsule` handle (~36×20pt effective hit area, well below the 44pt HIG minimum). Fixed by wrapping the Capsule in a `VStack` with `minHeight: 44` and attaching `.contentShape(Rectangle())` plus the gesture to that container. The gesture is on the header region only — not the `ScrollView` content — per RESEARCH.md Pitfall 4.

**Bug 2 (snap ignores dragOffset):** The position-based snap branch compared `currentHeight < midpoint`, but `currentHeight` is derived from `state` only — it never incorporated the in-flight `dragOffset`. So any slow drag always evaluated to the current state (peek → stayed peek). Fixed by extracting a `bottomSheetSnapState()` free function that computes `effectiveHeight = currentHeight - dragOffset`. Upward drag = negative `dragOffset` = larger `effectiveHeight` approaching `fullHeight` — which correctly crosses the midpoint for a meaningful drag.

The function follows the same pattern as `bottomSheetTargetOffset` (file-level free function), giving the new `BottomSheetSnapTests` test suite and the production `body` a shared contract. 6 test cases cover: slow drag past midpoint → `.full` (the root-cause case), small drag stays `.peek`, fast flick up/down, slow drag from full past midpoint, and no-drag baseline.

Also added a tap-on-handle toggle (peek↔full) using the same helper, and fixed peek stat-chip label clipping by adding explicit `.padding(.bottom, theme.spacing.l)` to the peek content so chip labels clear the rounded sheet corner and the iOS 26 floating tab bar.

### Task 2: Globe re-frame to visited content on Passport tab entry

The `TrackingMapView` `UIViewRepresentable` persisted camera state across tab switches (by design — Pitfall 1 warns against unconditional `setRegion` in `updateUIView`). The fix uses a token-based change detection pattern:

- `TrackingMapView` gains `frameToken: Int`, `targetRegion: MKCoordinateRegion?`, and `animateReframe: Bool` inputs.
- `GlobeOverlayCoordinator` gains `lastFrameToken: Int = -1`. In `updateUIView`, when `frameToken != lastFrameToken`, `setRegion` is called and the coordinator updates its stored token. This fires exactly once per increment — not on every redraw.
- `TrackingViewModel` gains `globeFrameToken`, a `visitedRegion` computed property (polygon bounding box → park annotation bbox → continental US default), and `requestGlobeReframe()`.
- `TrackingView` calls `requestGlobeReframe()` at the end of `.task` (after GeoJSON loads) and in `.onAppear` (tab re-entry).

TRACK-08 preserved: `grep -c "SavedPlace" TrackingMapView.swift == 0`.

## Tests

| Suite | Cases | Result |
|-------|-------|--------|
| BottomSheetInsetTests (existing) | 2 | GREEN |
| BottomSheetSnapTests (new, 08-03) | 6 | GREEN |

Key cases:
- `slowDragPastMidpointFromPeekResolvesToFull` — the exact root-cause bug from the audit
- `smallSlowDragBelowMidpointStaysPeek` — ensures partial drags don't accidentally open
- `fastUpwardFlickSnapsToFull` / `fastDownwardFlickSnapsToPeek` — velocity branch preserved
- `slowDragFromFullPastMidpointReturnsToPeek` — closing drag also uses effectiveHeight
- `noDragFromPeekStaysPeek` — zero-offset baseline

## Deviations from Plan

None — plan executed exactly as written.

## Acceptance Criteria Verification

| Criterion | Result |
|-----------|--------|
| `grep -Ec "currentHeight - dragOffset\|effectiveHeight" BottomSheetView.swift` ≥ 1 | 7 |
| `grep -c "currentHeight < midpoint" BottomSheetView.swift` == 0 | 0 |
| `grep -c "contentShape" BottomSheetView.swift` ≥ 1 | 3 |
| BottomSheetInsetTests passes including new snap cases and preserved 616 assertion | PASS |
| `grep -c "setRegion" TrackingMapView.swift` ≥ 1 | 10 |
| `grep -Ec "targetRegion\|frameToken\|reframe\|setRegion" TrackingView.swift` ≥ 1 | 4 |
| `grep -c "SavedPlace" TrackingMapView.swift` == 0 | 0 |
| Build succeeds | PASS |

## Human-Verify Notes

- **Slow drag opens sheet:** A slow deliberate upward drag anywhere on the peek header (the ~44pt tall region above the stat chips) now expands the Passport sheet to full. Previously only a fast flick worked.
- **Peek labels unclipped:** The "Places / States / Parks" labels below the count numbers are fully visible above the iOS 26 floating tab bar.
- **Globe re-frames on tab entry:** Pan the globe to an empty area (e.g. Antarctica), switch to another tab, return to Passport — the globe re-centers on the visited content region. First appear also frames to visited content after GeoJSON loads.

## Threat Flags

None — all changes are pure local UI arithmetic and camera framing. No new network surfaces, auth paths, or schema changes.

## Self-Check: PASSED

Files exist:
- TripTracker/Features/Map/BottomSheetView.swift: FOUND
- TripTracker/Features/Tracking/TrackingMapView.swift: FOUND
- TripTracker/Features/Tracking/TrackingViewModel.swift: FOUND
- TripTracker/Features/Tracking/TrackingView.swift: FOUND
- TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift: FOUND
- TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift: FOUND

Commits exist:
- 8194f88: feat(08-03): grabbable header drag + dragOffset-aware snap + peek unclipping
- 9409452: feat(08-03): re-frame globe to visited content on Passport tab entry
