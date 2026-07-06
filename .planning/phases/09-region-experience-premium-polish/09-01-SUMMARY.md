---
phase: 09-region-experience-premium-polish
plan: "01"
subsystem: core-contracts
tags: [tdd, red, contracts, theme, clustering, search, milestone]
dependency_graph:
  requires: []
  provides:
    - CanonicalRegion type (09-02 derives chips against it)
    - PlaceCluster type (09-03 implements computeClusters against it)
    - deriveChips/computeClusters/placeMatchesSearch/groupSectionTitle/isMilestoneNewState stubs
    - ThemeSpacing.iconSmall + ThemeSpacing.iconLarge tokens
    - Four failing test suites (RED) for 09-02 through 09-05
  affects:
    - TripTracker/Theme/Theme.swift (all consumers of ThemeSpacing)
tech_stack:
  added: []
  patterns:
    - File-level free function stubs (RED wave interface-first TDD)
    - PBXFileSystemSynchronizedRootGroup (auto file inclusion)
key_files:
  created:
    - TripTracker/Core/CanonicalRegion.swift
    - TripTracker/Core/MapClusterEngine.swift
    - TripTrackerTests/RegionBrowserTests/RegionBrowserTests.swift
    - TripTrackerTests/RegionBrowserTests/ClusterBubbleTests.swift
    - TripTrackerTests/PlacesTests/PlacesSearchTests.swift
    - TripTrackerTests/TrackingTests/CelebrationTests.swift
  modified:
    - TripTracker/Theme/Theme.swift
decisions:
  - "Build Xcode from worktree path (.claude/worktrees/agent-*/TripTracker.xcodeproj), not main repo path; PBXFileSystemSynchronizedRootGroup auto-includes worktree files"
  - "Secrets.xcconfig created as worktree-local gitignored placeholder (NPS_API_KEY=DEMO_KEY) to unblock build"
  - "ClusterBubbleTests.clusterCenterIsWithinBoundingRegion vacuously passes in RED (empty cluster array satisfies loop) — acceptable; real assertion fires in GREEN when 09-03 ships clusters"
  - "CelebrationTests: milestoneNewStateReturnsFalseForKnownCode and milestoneNewStateReturnsFalseForNilCode vacuously pass in RED (stub returns false); milestoneNewStateReturnsTrueForNewCode FAILS as expected"
metrics:
  duration_seconds: 4584
  completed_date: "2026-07-06T04:41:02Z"
  tasks_completed: 2
  files_changed: 7
---

# Phase 09 Plan 01: Shared Contracts + RED Test Suites Summary

**One-liner:** Interface-first TDD wave — CanonicalRegion/PlaceCluster value types, four file-level free-function stubs, iconSmall/iconLarge theme tokens, and four failing test suites that pin all downstream plan behaviors.

## What Was Built

### Task 1: Shared contracts + theme tokens (commit 78b8cf1)

**CanonicalRegion.swift** (new, TripTracker/Core/)
- `struct CanonicalRegion: Equatable, Sendable` with `displayName: String`, `stateCode: String?`, `countryCode: String?`
- `func deriveChips(from:) -> [CanonicalRegion]` — RED stub returning `[]`
- `func placeMatchesSearch(_:query:) -> Bool` — RED stub returning `false` (09-04)
- `func groupSectionTitle(for:) -> String` — RED stub returning `"Unsorted"` (09-04)
- `func isMilestoneNewState(place:codesBefore:) -> Bool` — RED stub returning `false` (09-05)

**MapClusterEngine.swift** (new, TripTracker/Core/)
- `struct PlaceCluster: Sendable` with `center: CLLocationCoordinate2D`, `count: Int`, `boundingRegion: MKCoordinateRegion`
- `func computeClusters(_:in:gridSize:) -> [PlaceCluster]` — RED stub returning `[]`

**Theme.swift** (modified, TripTracker/Theme/)
- Added `let iconSmall: CGFloat` (20 pt) and `let iconLarge: CGFloat` (48 pt) to `struct ThemeSpacing`
- Updated `ThemeSpacing.standard` initializer to include both new fields
- No existing token values changed

### Task 2: Four RED failing test suites (commit cdec5a9)

**RegionBrowserTests.swift** (4 tests)
- `deriveChipsReturnsUtahChipForUTPlace` — FAILS (stub returns [])
- `deriveChipsDeduplicesSameStateCode` — FAILS (stub returns [])
- `deriveChipsExcludesNilCodePlace` — passes in RED (empty array satisfies isEmpty)
- `canonicalRegionEqualityIsCodeKeyed` — passes (pure type test, no stub dependency)

**ClusterBubbleTests.swift** (3 tests)
- `computeClustersReturnsSingleClusterForNearbyPair` — FAILS (stub returns [])
- `clusterCountEqualsNumberOfMemberPlaces` — FAILS (stub returns [])
- `clusterCenterIsWithinBoundingRegion` — passes vacuously (loop over [] skips all assertions)

**PlacesSearchTests.swift** (4 tests)
- `searchMatchesNameSubstringCaseInsensitive` — FAILS (stub returns false)
- `searchMatchesRegionSubstring` — FAILS (stub returns false)
- `groupSectionTitleForKnownStateCodeReturnsStateName` — FAILS (stub returns "Unsorted")
- `groupSectionTitleForNilCodesIsUnsorted` — passes in RED (stub returns "Unsorted" matching expectation)

**CelebrationTests.swift** (3 tests)
- `milestoneNewStateReturnsTrueForNewCode` — FAILS (stub returns false)
- `milestoneNewStateReturnsFalseForKnownCode` — passes vacuously (stub false matches false)
- `milestoneNewStateReturnsFalseForNilCode` — passes vacuously (stub false matches false)

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Xcode build path must be worktree, not main repo**
- **Found during:** Task 1 verification
- **Issue:** `xcodebuild` run from the main repo path (`/Users/.../TripTracker`) built the main repo's working copy, which doesn't contain worktree-new files. New source files only exist in the worktree filesystem; the main repo filesystem is separate.
- **Fix:** All `xcodebuild` calls use `-project $WT_ROOT/TripTracker.xcodeproj` so Xcode reads from the worktree directory where new files exist. `PBXFileSystemSynchronizedRootGroup` then auto-includes them.
- **Files modified:** None (build command adjustment only)
- **Commit:** N/A (build-time fix)

**2. [Rule 3 - Blocking] Secrets.xcconfig missing in worktree**
- **Found during:** Task 2 verification (build from worktree path failed)
- **Issue:** `Secrets.xcconfig` is gitignored and lives only in the main repo's working copy. The worktree doesn't have it, causing `Unable to open base configuration reference file` build error.
- **Fix:** Created `Secrets.xcconfig` in the worktree with the same placeholder content (`NPS_API_KEY = DEMO_KEY`). File is gitignored and will not be committed.
- **Files modified:** Secrets.xcconfig (worktree-local, gitignored, not committed)

## TDD Gate Compliance

- RED gate: `test(09-01)` commits exist at `78b8cf1` and `cdec5a9` — confirmed.
- GREEN gate: Not yet — this plan's purpose is RED only. GREEN gates are in plans 09-02 through 09-05.
- The four suites compile and have real failing assertions (TEST FAILED confirmed from xcodebuild run).

## Known Stubs

All stubs are intentional RED stubs for this TDD wave. They are marked `// RED stub` in source:

| Stub | File | Implements | When GREEN |
|------|------|------------|------------|
| `deriveChips(from:)` | CanonicalRegion.swift | Returns [] | 09-02 |
| `computeClusters(_:in:gridSize:)` | MapClusterEngine.swift | Returns [] | 09-03 |
| `placeMatchesSearch(_:query:)` | CanonicalRegion.swift | Returns false | 09-04 |
| `groupSectionTitle(for:)` | CanonicalRegion.swift | Returns "Unsorted" | 09-04 |
| `isMilestoneNewState(place:codesBefore:)` | CanonicalRegion.swift | Returns false | 09-05 |

These stubs are intentional and prevent the plan's goal from being "achieved" in the GREEN sense — they exist precisely so downstream plans have contracts to implement against.

## Threat Flags

No new network endpoints, auth paths, file access patterns, or schema changes introduced. Search text flows into `#Predicate` (compile-time macro, no injection vector). No packages added.

## Self-Check

## Self-Check: PASSED

All 6 created/modified files verified present. Both task commits (78b8cf1, cdec5a9) confirmed in git log.
