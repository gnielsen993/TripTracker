---
phase: 07-navigation-ia-overhaul
plan: "03"
subsystem: navigation
tags: [navigation, ia, passport, empty-state, tab-surgery, map-first, nav-01, nav-03, nav-05]
dependency_graph:
  requires: ["07-01", "07-02"]
  provides: ["PassportEmptyState", "Map-first 5-tab RootView", "selectedTab closures", "NAV-01 complete", "NAV-03 complete", "NAV-05 complete"]
  affects:
    - TripTracker/App/RootView.swift
    - TripTracker/Features/Tracking/TrackingView.swift
tech_stack:
  added: []
  patterns:
    - "Closure injection pattern for tab switching: selectedTab = N passed as onPlanAdventure/onNavigateToPlaces"
    - "Empty-state vs data-state conditional in BottomSheetView content with easeInOut(0.25) animation guard"
    - "book.closed.fill icon used for Passport tab (stamp.fill unavailable in iOS 26 SDK)"
key_files:
  created: []
  modified:
    - TripTracker/Features/Tracking/TrackingView.swift
  deleted:
    - TripTracker/Features/Home/HomeView.swift
decisions:
  - "D-01: 5-tab Map-first lineup (Map · Places · Passport · Planner · Settings) implemented"
  - "D-02: Dead Home tab deleted entirely — HomeView.swift removed from source and git"
  - "D-03: SavedPlacesMapView is the hero / first tab (tag 0)"
  - "D-07: Passport tab-label rename completed project-wide — zero 'Tracking' user-facing strings remain"
  - "D-09: Guided PassportEmptyState teaching the visited loop shown when all three @Query arrays are empty"
  - "book.closed.fill used for Passport icon per RESEARCH lines 311-326 (stamp.fill not in iOS 26 SDK)"
metrics:
  duration: 12
  completed: "2026-07-01"
  tasks_completed: 2
  files_modified: 2
  files_deleted: 1
---

# Phase 07 Plan 03: Map-First IA + PassportEmptyState + Closure Wiring Summary

**One-liner:** Map-first 5-tab RootView (Home deleted, Passport label, selectedTab closures) + PassportEmptyState guided empty card — NAV-01, NAV-03, NAV-05 delivered.

## Tasks Completed

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | PassportEmptyState in TrackingView + onNavigateToPlaces param (NAV-05) | db71b5a | TrackingView.swift |
| 2 | Project-wide "Tracking" audit + tab surgery in RootView (NAV-01, NAV-03) | 39a15e8 | RootView.swift, HomeView.swift (deleted) |

## What Was Built

### Task 1 — PassportEmptyState + onNavigateToPlaces (commit db71b5a)

Added `var onNavigateToPlaces: () -> Void = {}` to `TrackingView` as a stored property with a default no-op so `#Preview` and bare constructions compile before RootView wires the real closure.

Added `private struct PassportEmptyState: View` inside `TrackingView.swift`:
- Globe icon: `Image(systemName: "globe.americas")` at `.system(size: 40)` in `theme.colors.accentMuted`
- Heading: "Your Passport is empty" — `theme.typography.headline` + `theme.colors.textPrimary`
- Body: "Mark places, parks, and trails visited to fill your Passport." — `theme.typography.body` + `theme.colors.textSecondary` + centered + `theme.spacing.xl` horizontal padding
- CTA: text-only `Button` (no Capsule pill) — "Mark a place visited" in `theme.typography.callout` semibold `theme.colors.accent`, calling `onMarkVisited`
- VStack `spacing: theme.spacing.m`, center-aligned, `.accessibilityLabel("Mark a place visited")`

Wired the condition in the `BottomSheetView` content `VStack`: a `Group { if visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty { PassportEmptyState(...) } else { /* stat chips + hint */ } }` with `.animation(reduceMotion ? .none : .easeInOut(duration: 0.25), value: ...)` guarded by the existing `reduceMotion` environment. Stat chips and the swipe-up hint moved inside the `else` branch (data state only).

### Task 2 — Tab Surgery + HomeView Deletion + Preflight Audit (commit 39a15e8)

**Preflight audit:** `grep -rn '"Tracking"' TripTracker/ --include="*.swift"` returned exactly one hit — the `.tabItem { Label("Tracking", ...) }` in `RootView.swift`. Plan 02 had already cleared `TrackingView.swift`. No other user-facing `"Tracking"` strings existed anywhere in the project.

**Tab surgery:**
- Added `@State private var selectedTab: Int = 0` beside `pendingImportURL`
- Changed `TabView {` to `TabView(selection: $selectedTab) {`
- Rebuilt tab entries to exactly the 5-tab Map-first order (RESEARCH Example 3):
  - 0: `SavedPlacesMapView(onPlanAdventure: { selectedTab = 3 })` — `Label("Map", systemImage: "map")` `.tag(0)`
  - 1: `PlacesView()` — `Label("Places", systemImage: "mappin.and.ellipse")` `.tag(1)`
  - 2: `TrackingView(onNavigateToPlaces: { selectedTab = 1 })` — `Label("Passport", systemImage: "book.closed.fill")` `.tag(2)`
  - 3: `PlannerView()` — `Label("Planner", systemImage: "calendar")` `.tag(3)`
  - 4: `SettingsView()` — `Label("Settings", systemImage: "gearshape")` `.tag(4)`
- Removed `HomeView()` tab entry entirely
- All existing `.tint`, `.environment`, `.task`, `.onChange`, `.overlay`, `.onOpenURL`, `.sheet` wiring preserved unchanged
- No `@SceneStorage` introduced

**HomeView deletion:** `git rm TripTracker/Features/Home/HomeView.swift` — file deleted from source and tracked in the commit. The `TripTracker/Features/Home/` directory is now empty (retained as a folder placeholder; no impact on build).

## Acceptance Criteria Results

### Task 1

| Check | Result |
|-------|--------|
| `struct PassportEmptyState` present | PASS |
| `visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty` wired | PASS |
| `var onNavigateToPlaces` exists | PASS |
| `PassportEmptyState(onMarkVisited: onNavigateToPlaces)` wired | PASS |
| "Your Passport is empty" copy present | PASS |
| "Mark places, parks, and trails visited to fill your Passport." copy present | PASS |
| "Mark a place visited" copy present | PASS |
| No banned hard-codes (ultraThinMaterial, Color.black/white, hex literals) | PASS |
| `xcodebuild build` SUCCEEDED | PASS |

### Task 2

| Check | Result |
|-------|--------|
| Preflight audit: no other user-facing "Tracking" hit found | PASS |
| `! grep -rq '"Tracking"' TripTracker/ --include="*.swift"` | PASS |
| `! grep -rq "HomeView" TripTracker/ --include="*.swift"` | PASS |
| `! test -f TripTracker/Features/Home/HomeView.swift` | PASS |
| `! grep -q 'Label("Home"' TripTracker/App/RootView.swift` | PASS |
| `! grep -q 'Label("Tracking"' TripTracker/App/RootView.swift` | PASS |
| `Label("Passport", systemImage: "book.closed.fill")` present | PASS |
| `TabView(selection: $selectedTab)` present | PASS |
| `SavedPlacesMapView` is first tab with `.tag(0)` | PASS |
| `onPlanAdventure: { selectedTab = 3 }` present | PASS |
| `onNavigateToPlaces: { selectedTab = 1 }` present | PASS |
| `! grep -q "@SceneStorage" TripTracker/App/RootView.swift` | PASS |
| `xcodebuild build` SUCCEEDED | PASS |
| `NavigationTests` (BottomSheetInsetTests) GREEN | PASS |

## Deviations from Plan

None — plan executed exactly as written.

Note: The plan comments referenced a stamping icon (`stamp.fill`) as preferred for the Passport tab. The RESEARCH file (lines 311-326) confirmed it is not available in the iOS 26 SDK and directs `book.closed.fill` as the verified fallback. `book.closed.fill` was used. This is not a deviation — the plan itself specifies `book.closed.fill` in the action block.

## Known Stubs

None — all changes are functional production code. The `onPlanAdventure` stub from Plan 01 is now wired to a real `{ selectedTab = 3 }` closure.

## Threat Flags

None — pure UI re-wiring of existing local-only data paths. Deleting HomeView removes a dead placeholder. The empty state reads existing visited @Query arrays. Closures only change the selected tab index. No network, no new persistence, no external input, no schema change.

## Self-Check: PASSED

- `TripTracker/Features/Tracking/TrackingView.swift` — FOUND (modified)
- `TripTracker/App/RootView.swift` — FOUND (modified)
- `TripTracker/Features/Home/HomeView.swift` — CONFIRMED DELETED
- Commit db71b5a — FOUND (`feat(07-03): PassportEmptyState + onNavigateToPlaces in TrackingView (NAV-05)`)
- Commit 39a15e8 — FOUND (`feat(07-03): Map-first 5-tab RootView — delete HomeView, Passport label, selectedTab closures (NAV-01, NAV-03)`)
