---
phase: 02-core-save-loop
verified: 2026-05-25T23:10:31Z
status: gaps_found
score: 5/6 success criteria verified
overrides_applied: 0
gaps:
  - truth: "User can fill in name, coordinates, type, priority, source URL, and notes when saving a place"
    status: partial
    reason: "AddPlaceConfirmView only captures name + type at save time. Priority, source URL, and notes are NOT in the initial save form. Design decision D-02 in CONTEXT.md explicitly narrows the form to Name + Type only for capture speed, with remaining fields editable in PlaceDetailView. However, this deviates from SC-1's literal wording. Additionally, the 'View existing' button in the duplicate warning is a dead stub (empty action, TODO: Wire to PlaceDetailView in Wave 4) — PlaceDetailView now exists but the wiring was never completed."
    artifacts:
      - path: "TripTracker/Features/Capture/AddPlaceConfirmView.swift"
        issue: "No priority, source URL, or notes fields at save time. 'View existing' button at line 108 has an empty action body with an unreferenced TODO comment."
      - path: "TripTracker/Features/Capture/AddPlaceViewModel.swift"
        issue: "save(name:type:latitude:longitude:) does not accept priority, sourceURL, or notes parameters."
    missing:
      - "Either add priority/sourceURL/notes fields to AddPlaceConfirmView (aligning with SC-1 literal wording), or wire the 'View existing' button to navigate to PlaceDetailView for the existing place, and remove the TODO comment."
      - "The TODO on line 109 of AddPlaceConfirmView.swift lacks a formal issue reference (#123, PR #123, or DEF-*). It must be resolved or linked to a tracked issue."
---

# Phase 2: Core Save Loop Verification Report

**Phase Goal:** Users can save places manually, browse them on a full-bleed map with geographic and type filters, view them in a list, and control their theme — the central product interaction is end-to-end.

**Verified:** 2026-05-25T23:10:31Z
**Status:** GAPS FOUND
**Re-verification:** No — initial verification

---

## Goal Achievement

### Observable Truths (Success Criteria)

| # | Success Criterion | Status | Evidence |
|---|-------------------|--------|----------|
| SC-1 | User can open the app, tap "Add Place," fill in name, coordinates, type, priority, source URL, and notes, and see the new pin appear on the map immediately — the entire save flow takes under 5 taps. | PARTIAL | AddPlaceConfirmView captures name + type only. Priority, source URL, notes are absent from the save form (design decision D-02). The pin does appear on the map immediately via SwiftData + @Query. The flow is under 5 taps. The missing fields and a dead "View existing" button stub are the gap. |
| SC-2 | Zooming the map to Southern Utah shows only Southern Utah pins; zooming out reveals all pins — the geographic filter is the primary interaction and feels instant. | VERIFIED | `onMapCameraChange(frequency: .onEnd)` captures `visibleRegion`; `MapPlaceListContent` calls `filterByViewport()` post-fetch. All places are `Marker` items in the `Map` body — viewport does not filter the pins, only the list. List-only viewport filter is a known design constraint. |
| SC-3 | Horizontal type-chip filter and priority/visited toggle work on both the map and the list view simultaneously — changing a filter on the map reflects in the list without navigation. | VERIFIED | Single `FilterState` @Observable injected at app root; both `SavedPlacesMapView` and `PlacesView` declare `@Environment(FilterState.self)`. Both use the same `FilterChipRow()` component. `FilteredPlaceListContent` and `MapPlaceListContent` both build `#Predicate` from `FilterState` values at init. |
| SC-4 | Want-to-go and visited pins are visually distinct using `Marker` (system-drawn); tapping a pin shows a peek card; tapping the card opens full place detail — no custom SwiftUI `Annotation` is used for regular pins. | VERIFIED | `Marker` used exclusively (zero `Annotation(` occurrences in Map features). Tint: `theme.colors.success` for visited, `theme.colors.accent` for want-to-go. Tapping pin sets `selectedPlace` → peek card shows. Tapping card sets `navigationTarget` → `.navigationDestination(item:)` pushes `PlaceDetailView`. |
| SC-5 | When saving a place within ~500m of an existing pin the app surfaces a "possible duplicate" prompt before saving — user can dismiss and save anyway. | VERIFIED | `AddPlaceViewModel.checkForDuplicate(coordinate:in:thresholdMeters:500)` uses `CLLocation.distance(from:)`. Inline warning banner renders with "Save anyway" (functional) and "View existing" (stub — see SC-1 gap). `DuplicateDetectionTests`: 4 tests, all pass. |
| SC-6 | The Settings theme picker lets the user select any of the six adventure presets (Forest, Navy, Sand, Sage, Stone, Dusk) and toggle system/light/dark mode; the app re-themes without restart; location permission is requested with the mandated copy and never asks for always-on background location. | VERIFIED | `ThemePreset` enum has all 6 presets with light/dark anchors. `ThemePicker` (segmented mode picker + `LazyVGrid` of preset chips) is embedded in `SettingsView`. `ThemeManager` is `@Observable`; `RootView` reads `themeManager.theme(for:)` reactively — re-themes without restart. `NSLocationWhenInUseUsageDescription` = "used for nearby places and local trip planning". No `NSLocationAlwaysAndWhenInUseUsageDescription` key in `Info.plist`. |

**Score: 5/6 success criteria verified (SC-1 is PARTIAL)**

---

### Deferred Items

None. All gaps identified are actionable in this phase.

---

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `TripTracker/Core/FilterState.swift` | @Observable shared filter state | VERIFIED | @Observable @MainActor, no AppStorage/UserDefaults, correct properties |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | Full-bleed map, viewport filter, BottomSheet, FAB | VERIFIED | Map(.ignoresSafeArea), Marker pins, filterByViewport, BottomSheetView, FAB |
| `TripTracker/Features/Map/BottomSheetView.swift` | Custom DragGesture sheet | VERIFIED | Two states (peek 25%, full 80%), DragGesture on Capsule handle only |
| `TripTracker/Features/Map/FilterChipRow.swift` | Type chips + priority/visited toggles | VERIFIED | Horizontal ScrollView with PlaceType chips, Filters pill expanding priority + visited toggles |
| `TripTracker/Features/Map/PlaceCardView.swift` | Peek card component | VERIFIED | Type icon + name + priority dot + status badge, reusable |
| `TripTracker/Features/Capture/AddPlaceView.swift` | .sheet() container | VERIFIED | NavigationStack with two-step flow (search → confirm) |
| `TripTracker/Features/Capture/PlaceSearchView.swift` | MKLocalSearch + CLLocationUpdate | VERIFIED | .searchable, MKLocalSearch in ViewModel, CLLocationUpdate.liveUpdates() for GPS |
| `TripTracker/Features/Capture/AddPlaceConfirmView.swift` | name + type + inline duplicate warning | STUB (partial) | Has name + type + inline warning. Missing: priority, source URL, notes fields. "View existing" button is an empty action. |
| `TripTracker/Features/Capture/AddPlaceViewModel.swift` | checkForDuplicate (500m), search, save | VERIFIED | All three functions implemented; nonisolated checkForDuplicate; MKLocalSearch; SwiftData insert |
| `TripTracker/Features/Places/PlacesView.swift` | Filtered list sharing FilterState | VERIFIED | FilterChipRow + FilteredPlaceListContent using @Query subview-init pattern |
| `TripTracker/Features/Places/PlaceDetailView.swift` | @Bindable inline edit, priority picker, delete | VERIFIED | All fields inline-editable via @Bindable, confirmationDialog for delete, URL validation on submit |
| `TripTracker/App/TripTrackerApp.swift` | FilterState injection | VERIFIED | @State private var filterState = FilterState(); .environment(filterState) at WindowGroup |
| `TripTracker/Info.plist` | NSLocationWhenInUseUsageDescription | VERIFIED | "used for nearby places and local trip planning"; no always-on key |
| `TripTrackerTests/CoreSaveLoopTests/` (5 files) | All 5 test files | VERIFIED | 16 total @Test functions; TEST SUCCEEDED |

---

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `FilterState` | `SavedPlacesMapView` | `@Environment(FilterState.self)` | WIRED | Confirmed in source |
| `FilterState` | `PlacesView` | `@Environment(FilterState.self)` | WIRED | Confirmed in source |
| `TripTrackerApp` | `FilterState` | `.environment(filterState)` on WindowGroup | WIRED | Confirmed in TripTrackerApp.swift |
| `SavedPlacesMapView` | `PlaceDetailView` | `.navigationDestination(item: $navigationTarget)` | WIRED | Confirmed — peek card tap sets navigationTarget |
| `PlacesView` | `PlaceDetailView` | `NavigationLink(destination: PlaceDetailView(place:))` | WIRED | Confirmed in FilteredPlaceListContent |
| `AddPlaceViewModel.checkForDuplicate` | `AddPlaceConfirmView.performSave` | Called in `performSave(skipDuplicateCheck:)` | WIRED | Confirmed |
| `AddPlaceConfirmView` "View existing" button | `PlaceDetailView` | Empty action `{}` | NOT_WIRED | Button visible but action is empty stub. TODO without issue reference. |
| `ThemePicker` | `SettingsView` | Direct `ThemePicker()` call in List section | WIRED | Confirmed |
| `ThemeManager` | `RootView` | `themeManager.theme(for: systemScheme)` in body | WIRED | Re-themes reactively on preset/mode change |
| `DuplicateDetectionTests` | `AddPlaceViewModel.checkForDuplicate` | `vm.checkForDuplicate(coordinate:in:thresholdMeters:)` | WIRED | Confirmed — method exists, tests pass |
| `filterByViewport` (free function) | `MapPlaceListContent` | Called in body with visibleRegion bounds | WIRED | Confirmed |

---

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `SavedPlacesMapView` | `allPlaces: [SavedPlace]` | `@Query private var allPlaces` | Yes — SwiftData fetch from ModelContainer | FLOWING |
| `MapPlaceListContent` | `filteredPlaces: [SavedPlace]` | `@Query` with `#Predicate` from FilterState values | Yes — filtered SwiftData fetch | FLOWING |
| `PlacesView` → `FilteredPlaceListContent` | `places: [SavedPlace]` | `@Query` with `#Predicate` from FilterState values | Yes — filtered SwiftData fetch | FLOWING |
| `ThemePicker` | `manager.preset`, `manager.mode` | `ThemeManager` @Observable with UserDefaults backing | Yes — persisted, reactive | FLOWING |
| `AddPlaceViewModel.searchResults` | `[PlaceLookupResult]` | `MKLocalSearch(request:).start()` | Yes — live MapKit network call | FLOWING |

---

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Build compiles | `xcodebuild build -scheme TripTracker -destination 'iPhone 17 Pro'` | BUILD SUCCEEDED | PASS |
| All CoreSaveLoop tests pass | `xcodebuild test -only-testing:TripTrackerTests/CoreSaveLoopTests` | TEST SUCCEEDED (16 tests) | PASS |
| No `Annotation(` usage in Map features | `grep -r "Annotation(" Features/Map/ \| grep -v "//"` | 0 results | PASS |
| No `NSLocationAlwaysAndWhenInUseUsageDescription` in plist | `grep "AlwaysAndWhenInUse" Info.plist` | absent | PASS |
| No `AppStorage`/`UserDefaults` in FilterState | `grep -E "AppStorage\|UserDefaults" FilterState.swift` | Only in comment | PASS |
| No `presentationDetents` in Capture or Map code | `grep "presentationDetents" Capture/ Map/ -r` | Only in comments | PASS |
| `name.count <= 200` input validation | `grep "name.count <= 200" AddPlaceConfirmView.swift` | Line 187 confirmed | PASS |
| `Marker(` present in map view | `grep "Marker(" SavedPlacesMapView.swift` | Line 76 confirmed | PASS |
| `filterByViewport` free function accessible | `grep "func filterByViewport" SavedPlacesMapView.swift` | Line 35 confirmed | PASS |

---

### Probe Execution

No probe scripts found or declared for this phase. SKIPPED.

---

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|------------|-------------|--------|---------|
| PLACE-01 | 02-01 | Manual save with name, coordinates, type, notes, priority | PARTIAL | Name + type captured at save; priority/notes/sourceURL only in PlaceDetailView (D-02 decision) |
| PLACE-02 | 02-01 | Place type: hike, food/restaurant, viewpoint, pull-off, activity, lodging, city/region | WARNING | 8 types in enum: hike, restaurant, lodging, viewpoint, activity, city, park, other. "pull-off" is absent; "park" and "other" substituted. UI spec lists same 8 (no pull-off). Not documented as explicit design decision. |
| PLACE-03 | 02-01 | Priority: must-see, high, medium, low | SATISFIED | `PlacePriority`: mustDo, high, normal, low — 4 levels; picker in PlaceDetailView |
| PLACE-04 | 02-01 | Source URL editable | PARTIAL | Source URL editable in PlaceDetailView only, not at initial save (D-02 decision) |
| PLACE-05 | 02-01 | Edit any field after capture | SATISFIED | PlaceDetailView with @Bindable inline editing for all fields |
| PLACE-06 | 02-01 | Delete a saved place | SATISFIED | Swipe-to-delete in PlacesView list; Delete button in PlaceDetailView with confirmationDialog |
| PLACE-07 | 02-01 | Duplicate signal within ~500m | SATISFIED | checkForDuplicate with CLLocation.distance; inline warning rendered; 4/4 duplicate tests pass |
| MAP-01 | 02-01 | Full-bleed map with all pins | SATISFIED | Map(.ignoresSafeArea(.all)) with Marker for every place with non-nil coordinates |
| MAP-02 | 02-01 | Filter by region (viewport) | SATISFIED | onMapCameraChange + filterByViewport applied to list in MapPlaceListContent |
| MAP-03 | 02-01 | Filter by type via horizontal chips | SATISFIED | FilterChipRow with ForEach(PlaceType.allCases) chips; FilterState.selectedTypes drives @Query |
| MAP-04 | 02-01 | Filter by priority and visited/unvisited | SATISFIED | Filters pill expands priority pills + visited/want-to-go toggles; all drive FilterState |
| MAP-05 | 02-01 | Visually distinct visited vs want-to-go pins | SATISFIED | Marker tint: theme.colors.success (visited) vs theme.colors.accent (want-to-go) |
| MAP-06 | 02-01 | Peek card on pin tap, full detail on card tap | SATISFIED | selectedPlace → PlaceCardView peek; navigationTarget → navigationDestination → PlaceDetailView |
| MAP-07 | 02-01 | List view with same active filters as map | SATISFIED | PlacesView uses same FilterState; FilterChipRow shared component |
| MAP-08 | 02-01 | Marker (system-drawn), no custom Annotation | SATISFIED | Zero Annotation( occurrences in Map features |
| SETT-01 | 02-06 | Theme preset + light/dark/system mode picker | SATISFIED | ThemePicker in SettingsView; all 6 presets; ThemeMode: system/light/dark |
| SETT-04 | 02-06 | Location permission copy | SATISFIED | Info.plist: "used for nearby places and local trip planning"; SettingsView Location section with expanded copy |
| SETT-05 | 02-06 | No always-on background location | SATISFIED | NSLocationAlwaysAndWhenInUseUsageDescription absent from Info.plist; CLLocationUpdate.liveUpdates() breaks on first fix |

---

### Static Constraint Checks

| Constraint | Check | Result | Status |
|-----------|-------|--------|--------|
| MAP-08 / D-16: No Annotation in map features | `grep -r "Annotation(" Features/Map/ \| grep -v "//"` | 0 results | PASS |
| SETT-05: No always-on location key | `grep "NSLocationAlwaysAndWhenInUseUsageDescription" Info.plist` | absent | PASS |
| D-07: FilterState session-only (no AppStorage/UserDefaults) | `grep -E "AppStorage\|UserDefaults" Core/FilterState.swift` | Appears only in a comment line | PASS |
| D-14: No presentationDetents in Capture | `grep "presentationDetents" Features/Capture/ -r` | Comments only | PASS |
| D-14: No presentationDetents in Map | `grep "presentationDetents" Features/Map/ -r` | Comments only | PASS |
| V5 / T-02-04-01: name ≤ 200 chars validation | `grep "name.count <= 200" AddPlaceConfirmView.swift` | Line 187 confirmed | PASS |
| D-16 / MAP-08: Marker present | `grep "Marker(" SavedPlacesMapView.swift` | Line 76 confirmed | PASS |
| Free function accessible to tests | `grep "func filterByViewport" SavedPlacesMapView.swift` | Line 35 confirmed | PASS |

---

### Test Results

| Test Group | Tests | Status |
|-----------|-------|--------|
| `FilterStateTests` | 5 @Test functions | PASS |
| `DuplicateDetectionTests` | 4 @Test functions | PASS |
| `AddPlaceViewModelTests` | 2 @Test functions | PASS |
| `PlaceDetailTests` | 2 @Test functions | PASS |
| `ViewportPredicateTests` | 3 @Test functions | PASS |
| **Total** | **16 tests** | **TEST SUCCEEDED** |

---

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| `AddPlaceConfirmView.swift` | 109 | `// TODO: Wire to PlaceDetailView in Wave 4` (no issue reference) | BLOCKER | Debt marker gate: TODO without #issue, PR #, or DEF-* reference. PlaceDetailView now exists (delivered in Plan 05) but the wiring was never completed. The "View existing" button is visible to users but does nothing. |

---

### Human Verification Required

#### 1. SC-1 Scoping Decision — D-02 Acceptance

**Test:** Review whether the design decision D-02 ("Add Place form is minimal: Name + Type only at save time") is an accepted trade-off against SC-1's literal requirement ("fill in name, coordinates, type, priority, source URL, and notes").

**Expected:** Either:
  - (a) Accept D-02 as intentional: the core "capture must be fast" constraint outweighs the literal wording of SC-1. Priority, sourceURL, and notes are always editable in PlaceDetailView immediately after saving. Mark SC-1 as PASSED with override.
  - (b) Require the form to include priority/sourceURL/notes fields to satisfy SC-1 literally.

**Why human:** This is a product decision (speed vs completeness of initial capture), not a code correctness issue. D-02 is documented in CONTEXT.md and the STRIDE threat model explicitly calls out sourceURL as "not exposed in Add Place form (D-02)." The decision was intentional but not formally accepted as an override to SC-1.

#### 2. PLACE-02 "pull-off" Type Gap

**Test:** Confirm whether "pull-off" as a place type was intentionally replaced by "park" + "other" or was accidentally omitted.

**Expected:** The UI spec (02-UI-SPEC.md line 204-206) lists 8 types without "pull-off," suggesting it was deliberately replaced. But no CONTEXT.md or DISCUSSION-LOG entry documents this substitution.

**Why human:** Whether "park" adequately covers pull-off use cases is a product judgment call. If accepted, PLACE-02 should be considered satisfied. If not, `PlaceType.pullOff` needs to be added (with a schema version bump per D-02 constraint in CONTEXT.md).

#### 3. "View Existing" Button Wiring

**Test:** Tap "Add Place," search for a location within 500m of an existing pin, proceed to confirm step. When the inline duplicate warning appears, tap "View existing."

**Expected:** Should navigate to the existing place's detail view. Currently: nothing happens.

**Why human:** This is a regression in UX — the button is visible but dead. Whether it blocks SC-5 acceptance depends on whether "signals a potential duplicate" requires the view-existing path to be functional. The "Save anyway" path works correctly.

---

### Gaps Summary

**One gap blocks phase closure:**

The `AddPlaceConfirmView.swift` has an unreferenced `TODO` on line 109 (`// TODO: Wire to PlaceDetailView in Wave 4`). Per the debt marker gate, any `TODO` without a formal issue reference (`#123`, `PR #123`, or `DEF-*`) is a blocker. The referenced "Wave 4" (Plan 05) has been delivered, but the wiring was not done. The "View existing" button in the duplicate warning is user-visible UI that does nothing.

**Two additional concerns require human decision before final closure:**

1. SC-1 partial satisfaction: The add-place form deliberately omits priority, sourceURL, and notes (D-02). This is documented as a design decision but not formally overridden against SC-1.
2. PLACE-02 "pull-off" type: Present in REQUIREMENTS.md but absent from `PlaceType` enum and UI spec, without a documented decision.

**Root cause grouping:** Both the TODO stub and the D-02/SC-1 deviation stem from the same commit chain (Plan 04 capture flow). The "View existing" fix is a small wiring task; the SC-1 override is a product decision.

---

_Verified: 2026-05-25T23:10:31Z_
_Verifier: Claude (gsd-verifier)_
