---
phase: 02-core-save-loop
plan: "01"
subsystem: tests
tags: [tdd, red-phase, wave-0, swift-testing, swiftdata]
dependency_graph:
  requires: []
  provides:
    - TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift
    - TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift
    - TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift
    - TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift
    - TripTrackerTests/CoreSaveLoopTests/ViewportPredicateTests.swift
  affects: []
tech_stack:
  added: []
  patterns:
    - Swift Testing (@Test, #expect, @MainActor struct)
    - In-memory SwiftData container (isStoredInMemoryOnly: true)
    - TDD RED phase — tests reference non-existent types to spec behavior before implementation
key_files:
  created:
    - TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift
    - TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift
    - TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift
    - TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift
    - TripTrackerTests/CoreSaveLoopTests/ViewportPredicateTests.swift
  modified: []
decisions:
  - "TDD Wave 0: all Phase 2 testable behaviors specified in failing tests before any implementation"
  - "PlaceDetailTests is GREEN at Wave 0 (SavedPlace exists); other 4 files are RED (types not yet created)"
  - "DuplicateDetection tests are pure — no ModelContainer needed (checkForDuplicate is a value function on the VM)"
  - "ViewportPredicate tests use in-memory post-fetch filter (not #Predicate) to avoid optional-chain crash risk"
metrics:
  duration: "66s"
  completed: "2026-05-25T21:59:04Z"
  tasks_completed: 3
  files_created: 5
  files_modified: 0
---

# Phase 2 Plan 01: Wave 0 TDD RED Test Stubs — Summary

Five Swift Testing test files specifying all testable Phase 2 behaviors before implementation begins.

## What Was Built

Created `TripTrackerTests/CoreSaveLoopTests/` directory and five test stub files:

| File | Status at Wave 0 | Tests | Types Referenced |
|------|-----------------|-------|-----------------|
| FilterStateTests.swift | RED (compile-fail) | 5 | `FilterState` (not yet created) |
| DuplicateDetectionTests.swift | RED (compile-fail) | 4 | `AddPlaceViewModel` (not yet created) |
| AddPlaceViewModelTests.swift | RED (compile-fail) | 2 | `AddPlaceViewModel(context:)` (not yet created) |
| PlaceDetailTests.swift | GREEN (compiles + passes) | 2 | `SavedPlace`, `ModelContext` (exist) |
| ViewportPredicateTests.swift | RED (compile-fail) | 3 | `filterByViewport(_:...)` (not yet created) |

**Total: 16 @Test functions across 5 files.**

## Behaviors Specified

### FilterState (Wave 1 creates `Core/FilterState.swift`)
- Initial state has no active filters (showVisited and showUnvisited both true)
- `selectedTypes.insert(.hike)` → `hasActiveFilters` is true
- `selectedPriorities.insert(.high)` → `hasActiveFilters` is true
- `showVisited = false` → `hasActiveFilters` is true
- `clearAll()` resets all filters back to default state

### AddPlaceViewModel — Duplicate Detection (Wave 1 creates `Features/Capture/AddPlaceViewModel.swift`)
- Place within 500m of candidate → `checkForDuplicate` returns non-nil
- Place far away (Grand Canyon vs Zion) → returns nil
- Empty place list → returns nil
- Exact coordinate match → returns non-nil

### AddPlaceViewModel — Save Flow (Wave 1)
- `save(name:type:latitude:longitude:)` inserts a SavedPlace into the ModelContext
- Saved place has correct name, type, and coordinates after fetch

### PlaceDetail — SwiftData Contract (GREEN at Wave 0)
- Inline edit via `place.name = "Updated"` + `context.save()` persists correctly
- `context.delete(place)` + `context.save()` removes the record

### Viewport Filter (Wave 2 creates `filterByViewport(_:minLat:maxLat:minLon:maxLon:)`)
- SavedPlace with `latitude = nil` is excluded from any bounding box
- Place at (37.3, -112.9) is included in Southern Utah bounding box (37.0–37.6, -113.2 to -112.6)
- Place at (36.1, -112.1) (Grand Canyon) is excluded from Southern Utah bounding box

## Commit

- `2ce4a53`: `test(02-01): TDD RED — Wave 0 failing test stubs for Phase 2 core save loop`

## Deviations from Plan

None — plan executed exactly as written.

## Known Stubs

None — test files are intentionally RED (spec behavior for types not yet created). PlaceDetailTests is intentionally GREEN (validates existing SwiftData contract). No placeholder data or TODO stubs.

## Self-Check: PASSED

- All 5 test files exist at `TripTrackerTests/CoreSaveLoopTests/`
- Commit `2ce4a53` confirmed in git log
- No accidental deletions in commit
- All files use Swift Testing framework (`import Testing`, `#expect`, `@Test`, `@MainActor struct`)
- FilterStateTests, DuplicateDetectionTests, AddPlaceViewModelTests, ViewportPredicateTests reference types/functions not yet in codebase (correct RED state)
- PlaceDetailTests uses only `SavedPlace`, `ModelContext`, `SwiftData` — all exist (correct GREEN state)
