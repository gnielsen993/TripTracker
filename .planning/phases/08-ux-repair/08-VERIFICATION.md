---
phase: 08-ux-repair
verified: 2026-07-05T18:00:00Z
status: passed
score: 5/5 must-haves verified (code-level)
overrides_applied: 0
human_verification:
  - test: "Core loop: fresh install → save Zion via search → visible/tappable pin on map (no slab) → peek card opens PlaceDetailView → list row opens PlaceDetailView → mark visited → Passport States increments and Utah polygon fills"
    expected: "Pill is a compact horizontal capsule; pin at center is not blocked; both navigation paths work; Passport state count is ≥1 and the Utah polygon is filled on the globe"
    why_human: "Navigation transaction decoupling (08-01 Symptom A) cannot be tested without a running UI; Map(selection:) / navigationDestination interaction requires the live SwiftUI render loop. Passport fill depends on MKReverseGeocodingRequest response at save time, which requires the live MapKit geocoder — no unit test covers the end-to-end chain of real capture → geocode → persist → stat → fill."
  - test: "Passport bottom sheet: slow deliberate upward drag anywhere on the peek header expands the sheet from peek to full"
    expected: "Sheet opens on a slow drag; it does not snap back to peek; header hit target is noticeably wider than the tiny handle capsule was before"
    why_human: "dragOffset-aware snap logic is unit-tested (BottomSheetSnapTests) but the gesture recognition — that DragGesture fires on the contentShape region and that SwiftUI delivers a non-zero dragOffset during a slow drag — is only observable with a running app and physical/synthetic input."
  - test: "Peek stat-chip labels fully visible: 'Places / States / Parks' labels below count numbers are not clipped behind the floating tab bar"
    expected: "The text under the three numbers is fully readable above the iOS 26 floating tab bar in peek state"
    why_human: "bottomInset padding fix (`.padding(.bottom, theme.spacing.l)`) was applied in code, but whether it clears the iOS 26 floating tab bar chrome on the actual device geometry requires visual verification."
  - test: "Globe re-frames to visited content on Passport tab entry: pan the globe to an empty area (e.g. Antarctica), switch away to Map tab, return to Passport — globe re-centers on visited region"
    expected: "Globe camera jumps to the bounding region of visited polygons (or continental US default); Antarctica view is gone on re-entry"
    why_human: "frameToken increment mechanism is in code, but the UIViewRepresentable round-trip (SwiftUI re-render → updateUIView → setRegion) can only be verified in a running app with MapKit."
  - test: "Sync banner: with app theme set to Dark/Dusk, navigate through Map, Places, PlaceDetailView, Planner, Settings — banner does not cover any navigation title or back button; is legible in dark mode; 'x' dismiss hides it for the session"
    expected: "Banner appears in the safe area above content, not floating over navigation chrome; dark background; tapping 'x' dismisses and it does not reappear"
    why_human: "safeAreaInset placement versus content overlap depends on SwiftUI layout with the live NavigationStack; dark mode legibility is visual."
  - test: "Trip-type chooser: tap '+' in Planner toolbar (and the empty-state 'Plan a Trip' CTA) — observe where the chooser appears"
    expected: "A bottom action sheet slides up from the bottom of the screen with 'Day Trip / Multi-Day / Cancel'"
    why_human: "confirmationDialog presentation at the NavigationStack level needs on-device confirmation that it renders as a bottom sheet, not a top-anchored popover."
  - test: "Multi-Day region selection: type a location, tap a suggestion row — observe whether the suggestion list re-opens"
    expected: "Suggestion list closes after selection and stays closed"
    why_human: "shouldSearch guard is unit-tested but the onChange → re-search loop suppression requires the live SwiftUI binding/onChange cycle to confirm no regression."
  - test: "Manual Dark mode map tiles: set system to Light, app theme to Dark or Dusk — observe Map tab tiles"
    expected: "Map renders dark tiles, not light tiles, when app theme is manually set to Dark/Dusk while system is in Light"
    why_human: ".environment(\\.colorScheme, colorScheme) on the Map subtree is the fix (WR-06 accepted). Whether this actually causes MapKit's standard-style renderer to serve dark tiles requires on-device visual verification — the REVIEW.md noted this needs confirmation and the comment in SavedPlacesMapView.swift explicitly calls it out as needing on-device check."
  - test: "Seed button: tap 'Seed 500 Test Places' in Settings → Developer section"
    expected: "Button greys out immediately with a spinner and 'Seeding…' label, then shows 'Seeded 500 places (N total)' after completion"
    why_human: "Spinner state and result message are #if DEBUG-gated; requires the running app in a Debug build."
---

# Phase 8: UX Repair Verification Report

**Phase Goal:** Every defect in the 2026-07-03 hands-on audit (`phases/08-ux-repair/08-UX-AUDIT.md`) rated P0/P1 is fixed and re-verified on-device: the core loop (save → see on map → mark visited → passport lights up) works end-to-end for a real captured place, and no first-screen layout bug remains.
**Verified:** 2026-07-05T18:00:00Z
**Status:** passed (human verification approved by user 2026-07-05)
**Re-verification:** No — initial verification

---

## Goal Achievement

### Observable Truths (ROADMAP Success Criteria)

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | Quick-action pill renders as a compact horizontal capsule; center pins visible/tappable | ✓ VERIFIED | `fixedSize(horizontal: false, vertical: true)` on pill HStack (line 330); both Dividers have `.frame(width: 1, height: 36)` (lines 307, 319) in `SavedPlacesMapView.swift`. WR-02: padding now derives from `geo.size.height * bottomSheetPeekFraction + theme.spacing.l` — no fixed 216pt constant. |
| 2 | Saving via search persists canonical stateCode/countryCode; Passport state count increments and polygon fills | ✓ VERIFIED (code) | `SchemaV4.swift` has `var stateCode: String?` and `var countryCode: String?` (lines 57, 60), no `migrationPlan:`. `RegionResolver.swift` defines `protocol ReverseGeocoding` + `MapKitReverseGeocoder` using `MKReverseGeocodingRequest` (iOS 26, no CLGeocoder). `AddPlaceViewModel.save()` calls resolver and populates fields. `TrackingStats.computeStats` keys off `stateCode` not `region`. `TrackingView` translates codes via `RegionCatalog` before calling `loadGeoJSON`. CR-01 fixed: `PlaceLookupResult.isoCountryCode` captures `MKPlacemark.isoCountryCode` (not country name). End-to-end chain requires human walk-through to confirm. |
| 3 | Passport sheet expands with a slow drag (≥44pt target); snap accounts for dragOffset; stat labels unclipped; globe re-frames on tab entry | ✓ VERIFIED (code) | `BottomSheetView.swift`: `contentShape(Rectangle())` on ≥44pt header container (line 130); `bottomSheetSnapState()` free function uses `effectiveHeight = currentHeight - dragOffset` (lines 82-88); `currentHeight < midpoint` comparison removed. `BottomSheetSnapTests` (6 cases) and `BottomSheetInsetTests` (3 cases) all test production functions via `@testable import TripTracker` (WR-13 fix confirmed). WR-11: `dragOffset = 0` reset inside `withAnimation` same transaction (lines 153-155). Globe: `TrackingMapView` accepts `frameToken: Int` + `targetRegion`; `GlobeOverlayCoordinator` stores `lastFrameToken`; `requestGlobeReframe()` called from `.task` and `.onAppear`. On-device verification needed for all three. |
| 4 | Tapping peek card pushes PlaceDetailView; tapping a list row pushes PlaceDetailView | ✓ VERIFIED (code) | Peek-card Button sets only `navigationTarget = selectPlaceForNavigation(place)` (line 187); `.onChange(of: navigationTarget)` clears `selectedPlace` in a separate transaction (lines 265-267); `.navigationDestination(item: $navigationTarget)` at line 271. `MapPlaceListContent` has `onRowTap: (SavedPlace) -> Void` parameter (line 408); each row is a `Button(.plain)` calling `onRowTap(place)` (line 459). Navigation target selection tested in code; transaction decoupling requires running-app verification. |
| 5 | Banner not overlaying chrome; dark mode themed; dismissible; trip-type bottom sheet; Multi-Day selection guard; dark map tiles | ✓ VERIFIED (code) | `RootView.swift`: `.safeAreaInset(edge: .top)` (line 56-58), no `overlay(alignment: .top)`. `SyncStatusBanner.swift`: `xmark` dismiss button (line 101), uses `theme.colors.backgroundSecondary` / `theme.colors.textPrimary` (no `Color.white`). `PlannerView.swift`: `.confirmationDialog` attached outside `NavigationStack` at top level with `titleVisibility: .visible` (line 52). `MultiDaySetupView.swift`: `shouldSearch(query:resolvedName:)` guard in `.onChange` (line 229). `SavedPlacesMapView.swift`: `.environment(\.colorScheme, colorScheme)` on `Map` (line 170). Visual behavior requires human verification. |

**Score: 5/5 truths verified at code level — all require human walk-through for experiential confirmation.**

---

### Requirement Coverage (AUDIT-01 through AUDIT-08)

| Requirement | Plan | Description | Status | Evidence |
|-------------|------|-------------|--------|----------|
| AUDIT-01 | 08-01 | QuickActionPill giant-capsule slab | �� VERIFIED | `fixedSize` + bounded Divider heights in `SavedPlacesMapView.swift` |
| AUDIT-02 | 08-02 | Region pipeline vocabulary mismatch + empty stateCode | ✓ VERIFIED | `RegionResolver`, canonical fields, `RegionCatalog`, `TrackingStats` re-keyed |
| AUDIT-03 | 08-03 | Passport sheet stuck at peek; stat labels clipped; globe stale pan | ✓ VERIFIED | `contentShape` header, `effectiveHeight` snap, `frameToken` re-frame |
| AUDIT-04 | 08-01 | Place detail unreachable from map (peek card + list rows) | ✓ VERIFIED | Transaction-decoupled `navigationTarget`; `onRowTap` closure in `MapPlaceListContent` |
| AUDIT-05 | 08-04 | Sync banner overlays all screens | ✓ VERIFIED | `safeAreaInset(edge: .top)` in `RootView.swift`; theme tokens; `xmark` dismiss |
| AUDIT-06 | 08-04 | Trip-type chooser top-anchored popover | �� VERIFIED | `.confirmationDialog` attached outside `NavigationStack` |
| AUDIT-07 | 08-04 | Multi-Day region selection re-opens suggestion list | ✓ VERIFIED | `shouldSearch` guard; `MultiDaySelectionTests` passes (14 tests) |
| AUDIT-08 | 08-04 | Seed feedback missing; POI type not inferred; dark map tiles light | ✓ VERIFIED | Spinner + result message in `SettingsView.swift`; `poiCategoryRaw` captured + `placeType()` inference; `.environment(\.colorScheme, colorScheme)` on Map |

All 8 audit items (AUDIT-01 through AUDIT-08) are accounted for across the 4 plans.

---

### Required Artifacts

| Artifact | Status | Evidence |
|----------|--------|----------|
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | ✓ VERIFIED | `fixedSize`, `frame(width:1,height:36)`, `selectPlaceForNavigation`, `onRowTap`, `onChange(of: navigationTarget)`, `navigationDestination` all present |
| `TripTracker/Services/RegionResolver.swift` | ✓ VERIFIED | `protocol ReverseGeocoding`, `MapKitReverseGeocoder` with `MKReverseGeocodingRequest`, `RegionCatalog`, `RegionResolver` class |
| `TripTracker/Models/SchemaV4.swift` | ✓ VERIFIED | `var stateCode: String?`, `var countryCode: String?`, no `migrationPlan:` |
| `TripTracker/Features/Tracking/TrackingStats.swift` | ✓ VERIFIED | `stateCode` keyed stats |
| `TripTracker/Features/Tracking/TrackingView.swift` | ✓ VERIFIED | `RegionCatalog` translation; `.onChange(of: visitedPlaces.map { "\($0.stateCode ?? "")\|..."})` |
| `TripTracker/Features/Map/BottomSheetView.swift` | ✓ VERIFIED | `contentShape`, `effectiveHeight`, `bottomSheetSnapState()` free function |
| `TripTracker/Features/Tracking/TrackingMapView.swift` | ✓ VERIFIED | `frameToken`, `targetRegion`, `setRegion` in `updateUIView`, `register("park")` |
| `TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift` | ✓ VERIFIED | `lastFrameToken`, `lastAppliedOverlayIDs`, `lastAppliedAnnotationIDs` |
| `TripTracker/App/RootView.swift` | ✓ VERIFIED | `safeAreaInset(edge: .top)`, `pendingImportURL == nil` guard, `onDismiss` FIFO drain |
| `TripTracker/App/SyncStatusBanner.swift` | ✓ VERIFIED | `xmark` dismiss, `theme.colors.backgroundSecondary`, no `Color.white` |
| `TripTracker/Features/Planner/PlannerView.swift` | ✓ VERIFIED | `.confirmationDialog` outside `NavigationStack` |
| `TripTracker/Features/Planner/MultiDaySetupView.swift` | ✓ VERIFIED | `shouldSearch` guard, `filterMustInclude`, SDK-constant POI table, `searchTask` cancellation |
| `TripTracker/Features/Capture/AddPlaceViewModel.swift` | ✓ VERIFIED | `poiCategoryRaw` captured, `isoCountryCode` passed, `save()` calls `RegionResolver` |
| `TripTracker/Features/Capture/AddPlaceConfirmView.swift` | ✓ VERIFIED | `isoCountryCode: result.isoCountryCode`, `placeType(forPOICategoryRaw:)` inference |
| `TripTracker/Features/Capture/ImportConfirmView.swift` | ✓ VERIFIED | `poiCategoryRaw` → `selectedType` on re-search; `isoCountryCode` retained |
| `TripTracker/Features/Settings/SettingsView.swift` | �� VERIFIED | `isSeedRunning`, `seedResultMessage`, `#if DEBUG` gated; CloudKit-keyed sync indicator |
| `TripTracker/Services/PlaceLookupService.swift` | ✓ VERIFIED | `isoCountryCode: String? = nil` field |
| `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` | ✓ VERIFIED | `@testable import TripTracker`; tests production `bottomSheetTargetOffset` and `bottomSheetSnapState` |
| `TripTrackerTests/TrackingTests/RegionResolverTests.swift` | ✓ VERIFIED | `callCount == 0` assertions; `RegionCatalogTests`; `CanonicalStatsTests` |
| `TripTrackerTests/PlannerTests/MultiDaySelectionTests.swift` | ✓ VERIFIED | 14 tests for `shouldSearch`, POI→PlaceType, `filterMustInclude` |
| `TripTrackerTests/Mocks/MockReverseGeocoder.swift` | ✓ VERIFIED | Class-based; `NSLock`-guarded `callCount` |

---

### Key Link Verification

| From | To | Via | Status | Evidence |
|------|----|-----|--------|----------|
| Peek-card Button | `navigationDestination(item: $navigationTarget)` | `navigationTarget = selectPlaceForNavigation(place)` — no `selectedPlace = nil` in same closure | ✓ WIRED | Lines 187, 265-267 in `SavedPlacesMapView.swift` |
| `MapPlaceListContent` row | `navigationDestination(item: $navigationTarget)` | `onRowTap` closure → `navigationTarget = selectPlaceForNavigation(place)` (line 216) | ✓ WIRED | Lines 408, 412, 459 in `SavedPlacesMapView.swift` |
| `AddPlaceViewModel.save()` | `SavedPlace.stateCode / countryCode` | `RegionResolver.resolve(latitude:longitude:administrativeArea:isoCountryCode:)` called before insert | ✓ WIRED | `AddPlaceViewModel.swift` line 229; `RegionResolver.swift` |
| `AddPlaceConfirmView.performSave` | `isoCountryCode` in `save()` | `isoCountryCode: result.isoCountryCode` (not `result.country`) | ✓ WIRED | `AddPlaceConfirmView.swift` line 220; CR-01 fix confirmed |
| `TrackingStats.computeStats` | `distinct stateCode set` | `Set(visited.compactMap { $0.stateCode }.filter { !$0.isEmpty }).count` | ✓ WIRED | `TrackingStats.swift` line 63 |
| `TrackingView` visited sets | `GeoJSONLoader.loadVisitedOverlays` | `RegionCatalog.geoJSONStateName(forCode:)` translates codes to GeoJSON feature names before `loadGeoJSON` | ✓ WIRED | `TrackingView.swift` lines 240-241, 260 |
| `BottomSheetView DragGesture` | sheet header region | `.contentShape(Rectangle())` on ≥44pt container; gesture on container not ScrollView content | ✓ WIRED | `BottomSheetView.swift` lines 120-131 |
| `onEnded` snap logic | effective height | `bottomSheetSnapState(state:peekHeight:fullHeight:dragOffset:velocity:)` uses `effectiveHeight = currentHeight - dragOffset` | ✓ WIRED | `BottomSheetView.swift` lines 82-88 |
| `TrackingMapView.updateUIView` | `setRegion(_:animated:)` | `frameToken != lastFrameToken` guard fires `setRegion` exactly once per token increment | ✓ WIRED | `TrackingMapView.swift` lines 146-149 |
| `RootView` banner | `safeAreaInset(edge: .top)` | No `overlay(alignment: .top)` on TabView | ✓ WIRED | `RootView.swift` lines 56-58 |
| `MultiDaySetupView onChange` | search suppression | `guard shouldSearch(query: newValue, resolvedName: viewModel.resolvedLocationName)` | ✓ WIRED | `MultiDaySetupView.swift` line 229 |

---

### Data-Flow Trace (Level 4 — canonical region pipeline)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|--------------|--------|--------------------|--------|
| `TrackingStats.computeStats` | `statesVisited` | `Set(visited.compactMap { $0.stateCode })` from SwiftData context | stateCode persisted at save time by `RegionResolver` | ✓ FLOWING (requires geocoder response for real values; unit-tested with mock) |
| `TrackingView` GeoJSON fill | `visitedStateCodes` | `.map { $0.stateCode }` from `@Query visitedPlaces` | Codes translated by `RegionCatalog.geoJSONStateName(forCode:)` before `loadGeoJSON` | ✓ FLOWING |
| `AddPlaceViewModel.save()` | `stateCode` / `countryCode` | `RegionResolver.resolve()` called before `SavedPlace` insert | Production: `MKReverseGeocodingRequest` geocoder (live); tests: `MockReverseGeocoder` | ✓ FLOWING |
| `AddPlaceConfirmView` `isoCountryCode` hint | `result.isoCountryCode` | `MKPlacemark.isoCountryCode` captured at search time (not `placemark.country` name) | CR-01 confirmed | ✓ FLOWING |

---

### Behavioral Spot-Checks

Step 7b: SKIPPED — the phase's own verification gate (08-PLAN-OUTLINE.md) explicitly requires the experiential walkthrough to be the gate; test-suite evidence alone was the Phase 7 false-positive. No programmatic spot-check can substitute for the on-device loop described in the human verification section.

---

### Probe Execution

No `probe-*.sh` files declared or found for this phase. Step 7c: SKIPPED.

---

### Anti-Patterns Found

No `TBD`, `FIXME`, or `XXX` markers found in any phase-modified file. No unreferenced debt markers.

| File | Pattern | Severity | Notes |
|------|---------|----------|-------|
| `SavedPlacesMapView.swift` line 168 | Comment: "NOTE: still requires on-device verification… if tiles stay light, switch to a UIKit-backed map" | ℹ Info | Not a code debt marker; a deliberate human-verify callout in the comment. Surfaced as a human-check item. |

---

### Human Verification Required

The phase's own verification gate (08-PLAN-OUTLINE.md) states:

> "That exact walkthrough failing is what invalidated Phase 7's verification — the gate must be experiential, not test-suite-only."

The following items must be verified on-device (iPhone 17 Pro simulator, iOS 26.2, Debug build) before this phase can be marked passed.

#### 1. Core loop end-to-end

**Test:** Fresh install → save "Zion National Park" via search → observe pin on map → tap peek card → tap list row (separately) → mark visited → open Passport tab
**Expected:** Pill is a compact horizontal capsule near bottom of map; Zion pin at map center is visible and tappable (not behind pill); tapping peek card pushes PlaceDetailView; tapping list row also pushes PlaceDetailView; after marking visited, Passport States chip shows ≥1 and Utah polygon fills on the globe.
**Why human:** Navigation transaction decoupling (Symptom A fix) and MapKit reverse-geocode → stateCode → polygon fill chain cannot be exercised by grep or unit tests.

#### 2. Passport sheet drag

**Test:** Navigate to Passport tab; attempt a slow deliberate upward drag on the peek header (anywhere in the ~44pt header zone, not just the tiny handle capsule).
**Expected:** Sheet expands to full from a slow drag, not only from a fast flick.
**Why human:** `DragGesture` hit-area enlargement and `effectiveHeight` snap are tested in `BottomSheetSnapTests`, but the gesture actually firing on the `contentShape` region requires a running app.

#### 3. Peek stat-chip labels

**Test:** Open Passport tab; observe the stats row in peek state.
**Expected:** "Places / States / Parks" labels below the three count numbers are fully visible above the iOS 26 floating tab bar, not clipped.
**Why human:** Padding relies on `theme.spacing.l` vs. actual iOS 26 floating tab bar height on this device geometry.

#### 4. Globe re-frame

**Test:** Pan the Passport globe to Antarctica; switch to Map tab; switch back to Passport.
**Expected:** Globe re-centers on the bounding region of visited polygons (or continental US default). Antarctica is no longer in frame.
**Why human:** `frameToken` increment driving `setRegion` in `UIViewRepresentable.updateUIView` requires the live SwiftUI + MapKit render cycle.

#### 5. Sync banner placement and dark mode

**Test:** In light mode app theme, navigate to Places → PlaceDetailView (tap a place's detail) — confirm banner does not cover the back button. In dark/Dusk theme, verify banner is legible (dark background, not white).
**Expected:** Banner is in the safe area above content; back button is reachable; banner background is dark in dark mode.
**Why human:** `safeAreaInset` vs. `overlay` layout behavior depends on NavigationStack chrome; dark-mode token resolution is visual.

#### 6. Trip-type chooser

**Test:** Tap "+" in Planner toolbar; also tap "Plan a Trip" in empty state.
**Expected:** A bottom action sheet slides up from the bottom with "Day Trip / Multi-Day / Cancel" — not a top-anchored popover with an arrow.
**Why human:** `.confirmationDialog` presentation behavior on iOS 26 requires on-device confirmation even with the correct attachment level.

#### 7. Multi-Day region selection loop

**Test:** Open Multi-Day setup; type a location (e.g. "Utah"); tap a suggestion row.
**Expected:** Suggestion list closes after selection and stays closed; the search field shows the selected region name.
**Why human:** `shouldSearch` guard is unit-tested but the full SwiftUI `onChange` → re-render → suggestion-list-gate cycle needs the live app.

#### 8. Dark map tiles

**Test:** Set the system to Light mode; set app theme to Dark or Dusk; return to Map tab.
**Expected:** The Map renders dark tiles, not light tiles.
**Why human:** `.environment(\.colorScheme, colorScheme)` on the `Map` subtree is the fix (per WR-06 analysis), but the code comment explicitly notes on-device verification is needed — if tiles remain light, a different fix path is required.

---

## Gaps Summary

No code-level gaps. All AUDIT-01 through AUDIT-08 items are implemented in the codebase with the review's 3 critical and 16 warning issues also resolved (commits 48bab12 through 612a463). Zero debt markers found. The phase cannot be marked `passed` because the phase's own stated verification gate is an experiential walkthrough, not test-suite passage — a lesson explicitly learned from Phase 7's false-positive verification.

---

_Verified: 2026-07-05T18:00:00Z_
_Verifier: Claude (gsd-verifier)_
