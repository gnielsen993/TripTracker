---
phase: 07-navigation-ia-overhaul
plan: "02"
subsystem: navigation
tags: [bottom-sheet, tracking, passport, d08-fix, layout, ios26]
dependency_graph:
  requires: ["07-00"]
  provides: ["bottomInset param in BottomSheetView", "D-08 Passport sheet fix", "Passport rename in TrackingView"]
  affects: ["TripTracker/Features/Map/BottomSheetView.swift", "TripTracker/Features/Tracking/TrackingView.swift"]
tech_stack:
  added: []
  patterns:
    - "GeometryReader as outermost body wrapper to read non-zero safeAreaInsets.bottom (RESEARCH.md Pitfall 1)"
    - "additive bottomInset parameter with default 0 to preserve existing callers"
    - "file-level pure free function to expose testable arithmetic for the peek-offset formula"
key_files:
  created: []
  modified:
    - TripTracker/Features/Map/BottomSheetView.swift
    - TripTracker/Features/Tracking/TrackingView.swift
decisions:
  - "D-07: 'Tracking' -> 'Passport' user-facing rename scoped to comments/labels in TrackingView.swift; code identifiers (TrackingView, TrackingViewModel, etc.) stay unchanged to avoid regressions"
  - "D-08: D-08 stuck/off-screen bottom-sheet bug fixed via additive bottomInset (default 0) so Map tab is unchanged; Passport tab supplies 49 + geo.safeAreaInsets.bottom from a body-level GeometryReader"
metrics:
  duration: 420
  completed_date: "2026-07-01"
  tasks: 2
  files: 2
---

# Phase 07 Plan 02: Passport Sheet D-08 Fix + Peek Hint + Rename Summary

**One-liner:** Additive `bottomInset` param on `BottomSheetView` fixes the off-screen Passport sheet via `49 + geo.safeAreaInsets.bottom` from a body-level `GeometryReader`, with a "Swipe up for parks & trails" peek hint and Passport rename.

## What Was Built

### Task 1 — bottomInset param + peek-offset helper in BottomSheetView (commit aa95f1c)

Added one stored property (`var bottomInset: CGFloat = 0`) after `@Binding var state`, modified the `targetOffset` formula to subtract it (`screenHeight - currentHeight + dragOffset - bottomInset`), and added a file-level `bottomSheetTargetOffset()` free function with a DocComment tying it to the Wave-0 BottomSheetInsetTests 616/699 contract. The DragGesture block, VStack layout, `.background`, `.clipShape`, `.overlay`, `.offset`, and `.animation` were untouched (Pitfall 4). Default of 0 leaves all existing call sites behavior-identical.

### Task 2 — TrackingView D-08 fix + hint + Passport rename (commit 759918c)

- Wrapped the existing `ZStack(alignment: .bottom)` in a `GeometryReader { geo in }` as the outermost `body` wrapper, ensuring `geo.safeAreaInsets.bottom` reads the real value (not 0 from inside `.ignoresSafeArea(.all)` — RESEARCH.md Pitfall 1).
- Changed the `BottomSheetView` call to pass `bottomInset: 49 + geo.safeAreaInsets.bottom`.
- `.toolbarVisibility(.hidden, for: .navigationBar)`, `.task`, and all three `.onChange` modifiers remain outside the `GeometryReader` closing brace, chaining on its result.
- Added "Swipe up for parks & trails" hint (chevron.up icon + caption text) below the peek-header HStack, with `.opacity(sheetState == .full ? 0 : 1)` and `.accessibilityHidden(sheetState == .full)`.
- Updated file header comments: "Tracking tab" → "Passport tab"; added D-08 fix description to header.
- No quoted `"Tracking"` string remains; no banned hard-codes (ultraThinMaterial, Color.black/white, hex literals).

## Verification Results

- `NavigationTests` GREEN (BottomSheetInsetTests: 616 at inset 83, 699 at inset 0 — both pass).
- `xcodebuild build` succeeds with 0 errors (2 pre-existing MapKit Sendable conformance warnings, out of scope).
- All grep gates pass: bottomInset wired, hint present, sheetState == .full guard, no peekFraction in TrackingView, no quoted "Tracking", no hard-codes.

## Deviations from Plan

None — plan executed exactly as written.

## Known Stubs

None — all changes are functional production code.

## Threat Flags

None — pure layout parameter + static hint label + comment rename. No new network endpoints, auth paths, file access, or schema changes.

## Self-Check

**Files created/modified:**
- `TripTracker/Features/Map/BottomSheetView.swift` — modified (bottomInset param, formula, helper)
- `TripTracker/Features/Tracking/TrackingView.swift` — modified (GeometryReader, hint, rename)

**Commits:**
- aa95f1c — `feat(07-02): add bottomInset param + peek-offset helper to BottomSheetView`
- 759918c — `feat(07-02): D-08 fix in TrackingView — GeometryReader + bottomInset + hint + Passport rename`

## Self-Check: PASSED
