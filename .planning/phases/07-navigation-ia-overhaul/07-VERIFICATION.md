---
phase: 07-navigation-ia-overhaul
verified: 2026-07-01T21:25:00-05:00
status: human_needed
score: 5/5 must-haves verified
overrides_applied: 0
human_verification:
  - test: "Launch app on simulator/device and confirm map is the landing tab"
    expected: "App opens directly to SavedPlacesMapView (map hero); tab bar shows exactly 5 items in order: Map · Places · Passport · Planner · Settings; no Home or dead tab is present"
    why_human: "Tab launch behavior and visual tab-bar order cannot be verified by grep or unit test — requires live render"
  - test: "Tap the pill 'Plan adventure' button on the Map tab"
    expected: "App switches to the Planner tab (tab index 3)"
    why_human: "Closure wiring to selectedTab = 3 is verified in code, but the tab-switch gesture must be confirmed visually"
  - test: "Open the Passport tab with zero visited places, parks, or trails"
    expected: "BottomSheetView peek area shows the PassportEmptyState: globe icon, 'Your Passport is empty' heading, 'Mark places, parks, and trails visited to fill your Passport.' body, and 'Mark a place visited' CTA button"
    why_human: "Empty-state conditional render depends on live @Query results from SwiftData; cannot verify without running the app"
  - test: "Tap 'Mark a place visited' CTA in the Passport empty state"
    expected: "App switches to the Places tab (tab index 1)"
    why_human: "Closure routing from PassportEmptyState.onMarkVisited → onNavigateToPlaces → selectedTab = 1 must be confirmed end-to-end at runtime"
  - test: "On the Passport tab, grab the bottom sheet handle from its peek position and drag upward"
    expected: "Sheet rises from a clearly visible peek position (above the tab bar, showing stat chips or empty state) to a full state showing StatsView, Parks, and Trails tabs — the sheet does NOT rest mostly off-screen"
    why_human: "The D-08 bottomInset fix (49 + geo.safeAreaInsets.bottom) addresses the off-screen resting position bug. The arithmetic contract is unit-tested (BottomSheetInsetTests), but the actual layout rendering on a real device/simulator must be confirmed"
  - test: "With visited data present, verify the 'Swipe up for parks & trails' hint in peek state"
    expected: "Hint (chevron.up icon + 'Swipe up for parks & trails' text) is visible in peek state; hint disappears in the full state"
    why_human: "opacity(0) toggle is verified in code but visual behavior depends on runtime sheet state"
  - test: "Pan the map to an area where multiple pins share the same majority region"
    expected: "A floating header appears at the top of the map reading '{Region} · {N} here'; panning to an area where no single region is majority (or no pins visible) causes the header to disappear"
    why_human: "RegionHeaderOverlay conditional render with .easeInOut animation must be confirmed visually on the live map"
---

# Phase 07: Navigation & IA Overhaul — Verification Report

**Phase Goal:** The app opens to a map-first hero with quick actions at hand, the dead placeholder Home tab is gone, and the visited-tracking tab is renamed and made fully usable — its stats/parks/trails sheet is reachable and its empty states explain how to populate the fill map.
**Verified:** 2026-07-01T21:25:00-05:00
**Status:** human_needed
**Re-verification:** No — initial verification

---

## Goal Achievement

### Observable Truths (Success Criteria from ROADMAP.md)

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | App launches on the map-first hero (SavedPlacesMapView) as the first tab; no dead/empty Home tab remains | VERIFIED | `RootView.swift` line 29: `SavedPlacesMapView` is tab `.tag(0)`; `HomeView.swift` deleted from repo; zero `HomeView` references in any `.swift` file; no `Label("Home"` in RootView |
| 2 | Quick actions (Save place, Plan adventure) are reachable directly from the hero screen | VERIFIED | `QuickActionPill` struct present in `SavedPlacesMapView.swift` (line 231); three-button pill (Save place, Plan adventure, Import place) replaces the old FAB; `onPlanAdventure: { selectedTab = 3 }` wired in RootView line 29 |
| 3 | The former "Tracking" tab is renamed consistently (tab label, navigation titles, in-app references) to "Passport" | VERIFIED | `Label("Passport", systemImage: "book.closed.fill")` at RootView line 38; zero `"Tracking"` quoted string literals project-wide (`grep -rn '"Tracking"'` returns no output); no `Label("Tracking"` in any `.swift` file |
| 4 | The renamed tab's bottom sheet can be grabbed from its peek position and dragged into full state | VERIFIED (code) / NEEDS HUMAN (runtime) | `BottomSheetView.bottomInset: CGFloat = 0` param at line 47; `targetOffset` formula subtracts `bottomInset` at line 63; `TrackingView` passes `bottomInset: 49 + geo.safeAreaInsets.bottom` at line 91; `BottomSheetInsetTests` confirms 616/699 arithmetic contract; **actual rendering on device is a human check** |
| 5 | With no visited data, the renamed tab shows a clear empty state explaining how to mark places, parks, and trails visited | VERIFIED (code) / NEEDS HUMAN (runtime) | `PassportEmptyState` struct at TrackingView line 267; condition `visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty` at line 98; all three copy strings confirmed: "Your Passport is empty", "Mark places, parks, and trails visited to fill your Passport.", "Mark a place visited"; CTA calls `onNavigateToPlaces` → `selectedTab = 1` |

**Score:** 5/5 truths verified in code. All 5 require human runtime confirmation for the behavioral dimension.

---

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `TripTracker/App/RootView.swift` | Map-first 5-tab TabView with selectedTab binding, Passport label/icon, closures wired | VERIFIED | `TabView(selection: $selectedTab)` at line 28; 5 tabs in correct order; `Label("Passport", systemImage: "book.closed.fill")`; `onPlanAdventure: { selectedTab = 3 }`; `onNavigateToPlaces: { selectedTab = 1 }` |
| `TripTracker/Features/Home/HomeView.swift` | Deleted | VERIFIED | File does not exist; no references to `HomeView` in any `.swift` file; Home directory empty |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | QuickActionPill + RegionHeaderOverlay + real regionLabel() | VERIFIED | `struct QuickActionPill` at line 231; `struct RegionHeaderOverlay` at line 312; `func regionLabel(for:visibleRegion:)` real impl at line 75; FAB (`bottomTrailing`) absent |
| `TripTracker/Features/Map/BottomSheetView.swift` | bottomInset param + targetOffset subtraction + bottomSheetTargetOffset() helper | VERIFIED | `var bottomInset: CGFloat = 0` at line 47; `let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset` at line 63; `func bottomSheetTargetOffset(...)` at line 31 with correct docstring and formula |
| `TripTracker/Features/Tracking/TrackingView.swift` | GeometryReader outermost + bottomInset supplied + PassportEmptyState + onNavigateToPlaces param | VERIFIED | `GeometryReader { geo in` at line 75 is outermost body wrapper; `.task` and `.onChange` attach after closing brace (line 210); `bottomInset: 49 + geo.safeAreaInsets.bottom` at line 91; `PassportEmptyState` at line 267; `var onNavigateToPlaces: () -> Void = {}` at line 50 |
| `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` | Self-contained arithmetic contract tests (GREEN) | VERIFIED | File exists; 2 tests confirm 616/699 contract; `** TEST SUCCEEDED **` confirmed by running `xcodebuild test -only-testing:TripTrackerTests/NavigationTests` |
| `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` | 4 regionLabel() tests (GREEN after Plan 01) | VERIFIED | File exists; 4 `@Test` functions covering nil-empty, nil-out-of-viewport, majority-region, and indeterminate cases; `** TEST SUCCEEDED **` confirmed |

---

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| RootView TabView | SavedPlacesMapView.onPlanAdventure | `selectedTab = 3` | VERIFIED | Line 29: `SavedPlacesMapView(onPlanAdventure: { selectedTab = 3 })` |
| RootView TabView | TrackingView.onNavigateToPlaces | `selectedTab = 1` | VERIFIED | Line 37: `TrackingView(onNavigateToPlaces: { selectedTab = 1 })` |
| PassportEmptyState CTA | onNavigateToPlaces → selectedTab = 1 | closure prop | VERIFIED | TrackingView line 99: `PassportEmptyState(onMarkVisited: onNavigateToPlaces)` |
| TrackingView body | BottomSheetView.bottomInset | `49 + geo.safeAreaInsets.bottom` from GeometryReader | VERIFIED | Line 91: `BottomSheetView(state: $sheetState, bottomInset: 49 + geo.safeAreaInsets.bottom)` |
| RegionHeaderOverlay | regionLabel(for: allPlaces, visibleRegion:) | conditional if-let overlay | VERIFIED | SavedPlacesMapView line 186: `if let label = regionLabel(for: allPlaces, visibleRegion: visibleRegion)` |
| QuickActionPill Save button | isAddingPlace → AddPlaceView sheet | `isAddingPlace = true` | VERIFIED | Line 195: `onSavePlace: { isAddingPlace = true }`; sheet at line 202 |
| Empty-state condition | all three @Query arrays | `visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty` | VERIFIED | TrackingView line 98 |

---

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `RegionHeaderOverlay` | `regionLabel(for: allPlaces, visibleRegion:)` | `@Query private var allPlaces: [SavedPlace]` (reactive SwiftData) + `visibleRegion` from `onMapCameraChange` | Yes — reads live SwiftData query results | FLOWING |
| `PassportEmptyState` condition | `visitedPlaces`, `visitedParks`, `completedTrails` | Three `@Query` properties with predicates filtering on statusRaw/isVisited/isCompleted | Yes — reactive SwiftData queries | FLOWING |
| `BottomSheetView` offset | `targetOffset` | `geo.safeAreaInsets.bottom` from `GeometryReader` + constant `49` | Yes — reads real device geometry | FLOWING |

---

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| NavigationTests suite (RegionHeaderTests + BottomSheetInsetTests) | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:TripTrackerTests/NavigationTests` | `** TEST SUCCEEDED **` (all 6 tests passing) | PASS |
| HomeView.swift deleted | `test -f TripTracker/Features/Home/HomeView.swift` | file not found | PASS |
| Zero HomeView references | `grep -rn "HomeView" TripTracker/ --include="*.swift"` | no output | PASS |
| Zero user-facing "Tracking" strings | `grep -rn '"Tracking"' TripTracker/ --include="*.swift"` | no output | PASS |
| Passport tab label/icon | `grep -q 'Label("Passport", systemImage: "book.closed.fill")' TripTracker/App/RootView.swift` | match found (line 38) | PASS |
| No @SceneStorage | `grep -q "@SceneStorage" TripTracker/App/RootView.swift` | no match | PASS |
| No banned hard-codes (ultraThinMaterial, hex literals) | grep across all 4 modified files | no output | PASS |
| QuickActionPill present, old FAB (bottomTrailing) absent | grep | QuickActionPill at line 231; bottomTrailing: no match | PASS |
| bottomInset wired in TrackingView | `grep -q "bottomInset: 49 + geo.safeAreaInsets.bottom"` | match at line 91 | PASS |
| GeometryReader is outermost in TrackingView body | line numbers: GeometryReader at 75, ZStack at 76, .toolbarVisibility/.task/.onChange after line 210 | confirmed | PASS |

---

### Probe Execution

No `scripts/*/tests/probe-*.sh` files declared or present for this phase. Step 7c: SKIPPED.

---

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|-------------|-------------|--------|----------|
| NAV-01 | 07-03-PLAN | Dead Home tab removed; app launches Map-first | SATISFIED | HomeView.swift deleted; no HomeView refs; SavedPlacesMapView is tag 0 in RootView |
| NAV-02 | 07-01-PLAN | Quick actions (Save place, Plan adventure) reachable from hero | SATISFIED | QuickActionPill with Save/Plan/Import in SavedPlacesMapView; onPlanAdventure wired |
| NAV-03 | 07-02-PLAN + 07-03-PLAN | Tracking→Passport rename consistently applied project-wide | SATISFIED | Label("Passport"), book.closed.fill icon; zero "Tracking" quoted strings anywhere in TripTracker/ |
| NAV-04 | 07-02-PLAN | Passport bottom sheet rests above tab bar and is grabbable to full state | SATISFIED (code) | bottomInset param added; formula verified; GeometryReader outermost; arithmetic contract unit-tested; **runtime behavior = human check** |
| NAV-05 | 07-03-PLAN | PassportEmptyState guides user when no visited data exists | SATISFIED (code) | PassportEmptyState with correct copy and CTA wired to Places tab; condition covers all three @Query arrays; **runtime render = human check** |

---

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| `SavedPlacesMapView.swift` | 280 | `.shadow(color: .black.opacity(0.2), ...)` | INFO | Explicitly permitted per UI-SPEC line 138 — drop shadow, not a fill color; documented in 07-01-SUMMARY.md |
| `TrackingView.swift` | 328 | `Color.clear` as inactive tab border fill | INFO | Standard SwiftUI transparent fill for inactive state — not a user-visible color hardcode; semantically equivalent to `.opacity(0)` on the rectangle |

No TBD/FIXME/XXX debt markers in any modified file.

---

### Human Verification Required

#### 1. Map-First Launch

**Test:** Launch the app fresh on a simulator or device (cold launch, not resume)
**Expected:** App opens directly to the map tab; tab bar shows exactly 5 tabs in order — Map · Places · Passport · Planner · Settings; no Home tab is present
**Why human:** Tab launch order is determined at runtime by SwiftUI TabView initialization; cannot be verified by static analysis

#### 2. Plan Adventure Pill → Planner Tab Switch

**Test:** On the Map tab, tap the "Plan adventure" button in the centered pill
**Expected:** App switches to the Planner tab (third from right in the tab bar)
**Why human:** Closure `{ selectedTab = 3 }` is wired in code; end-to-end tab switch requires runtime confirmation

#### 3. Passport Empty State Renders Correctly

**Test:** Open the Passport tab with no visited places, parks, or trails in the database (fresh install or cleared data)
**Expected:** Bottom sheet peek area shows: globe icon, "Your Passport is empty" heading, "Mark places, parks, and trails visited to fill your Passport." body text, "Mark a place visited" CTA button
**Why human:** Empty-state condition requires live @Query arrays to evaluate; render depends on actual SwiftData state at runtime

#### 4. Passport Empty State CTA → Places Tab Switch

**Test:** From the Passport empty state, tap "Mark a place visited"
**Expected:** App switches to the Places tab (second from left in the tab bar)
**Why human:** Closure chain `onMarkVisited → onNavigateToPlaces → selectedTab = 1` must be confirmed end-to-end at runtime

#### 5. Passport Sheet Resting Position (D-08 Fix)

**Test:** Open the Passport tab on a real device or simulator; observe the bottom sheet at rest
**Expected:** The sheet peek rests clearly above the tab bar with stat chips (or PassportEmptyState) fully visible; the drag handle is accessible; the sheet does NOT mostly hide below the bottom of the screen
**Why human:** The D-08 bottomInset fix (49 + geo.safeAreaInsets.bottom) addresses an off-screen resting bug; the arithmetic contract is unit-tested (BottomSheetInsetTests 616/699) but the actual rendered position varies by device and must be visually confirmed

#### 6. Passport Sheet Drag to Full State

**Test:** From the Passport tab with visited data, grab the drag handle and pull the sheet upward to the full state
**Expected:** Sheet rises smoothly to show StatsView (all 5 stat chips), Parks and Trails tab bar, and parks/trails list content; "Swipe up for parks & trails" hint disappears when the sheet is fully open
**Why human:** Sheet drag behavior, animation, and content visibility depend on runtime layout and gesture handling

#### 7. Region Header Shows and Hides on Map Pan

**Test:** On the Map tab with saved places that have `.region` values stored, pan the map to focus on a region where one state/country accounts for more than 50% of visible pins
**Expected:** A floating header appears at the top of the map reading "{Region} · {N} here"; panning to scatter the view across multiple regions (or to an area with no pins) causes the header to disappear
**Why human:** regionLabel() is fully unit-tested (RegionHeaderTests 4/4), but the visual overlay render, animation, and live map interaction must be confirmed

---

### Gaps Summary

No gaps blocking goal achievement. All 5 ROADMAP success criteria are satisfied in the codebase. The 7 human verification items are behavioral/visual runtime checks — the code evidence fully supports each claim, but the nature of UI behavior (tab switching, layout rendering, sheet position, animation) requires a live simulator or device pass.

**Two minor info-level observations:**
1. The `.shadow(color: .black.opacity(0.2))` on QuickActionPill uses a Color literal, but this is explicitly permitted by the UI-SPEC for drop shadows and documented in the phase SUMMARY.
2. `Color.clear` in TrackingTabButton's inactive border fill is semantically transparent — not a themed color violation.

Neither constitutes a gap.

---

_Verified: 2026-07-01T21:25:00-05:00_
_Verifier: Claude (gsd-verifier)_
