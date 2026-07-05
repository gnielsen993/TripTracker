---
phase: 08-ux-repair
reviewed: 2026-07-05T14:54:06Z
depth: standard
files_reviewed: 23
files_reviewed_list:
  - TripTracker/App/RootView.swift
  - TripTracker/App/SyncStatusBanner.swift
  - TripTracker/Features/Capture/AddPlaceConfirmView.swift
  - TripTracker/Features/Capture/AddPlaceViewModel.swift
  - TripTracker/Features/Capture/ImportConfirmView.swift
  - TripTracker/Features/Map/BottomSheetView.swift
  - TripTracker/Features/Map/SavedPlacesMapView.swift
  - TripTracker/Features/Planner/MultiDaySetupView.swift
  - TripTracker/Features/Planner/PlannerView.swift
  - TripTracker/Features/Settings/SettingsView.swift
  - TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift
  - TripTracker/Features/Tracking/TrackingMapView.swift
  - TripTracker/Features/Tracking/TrackingStats.swift
  - TripTracker/Features/Tracking/TrackingView.swift
  - TripTracker/Features/Tracking/TrackingViewModel.swift
  - TripTracker/Models/SchemaV4.swift
  - TripTracker/Services/PlaceLookupService.swift
  - TripTracker/Services/RegionResolver.swift
  - TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift
  - TripTrackerTests/NavigationTests/MapNavigationTests.swift
  - TripTrackerTests/PlannerTests/MultiDaySelectionTests.swift
  - TripTrackerTests/TrackingTests/RegionResolverTests.swift
  - TripTrackerTests/TrackingTests/StatsComputationTests.swift
findings:
  critical: 3
  warning: 16
  info: 9
  total: 28
status: issues_found
---

# Phase 8: Code Review Report

**Reviewed:** 2026-07-05T14:54:06Z
**Depth:** standard
**Files Reviewed:** 23
**Status:** issues_found

## Narrative Findings (AI reviewer)

## Summary

Reviewed the 18 source files and 5 test files touched by Phase 08 (UX repair: navigation fix, canonical region pipeline, bottom sheet drag, sync banner, Multi-Day search guard, POI inference, dark tiles). The bottom-sheet snap extraction (08-03), the RegionCatalog lookup tables, and the SchemaV4 additive fields (correctly optional, plan-less, frozen V3 copies) are solid.

However, the flagship 08-02 canonical region pipeline has a critical wiring defect: the manual capture flow passes a full country **name** where an ISO country **code** is required, persisting corrupted canonical data to SwiftData/CloudKit and defeating the exact stats/fill re-key the phase was built to fix. Separately, the Passport globe has a latent crash (unregistered annotation-view dequeue), and RootView's import-queue drain can silently discard a captured share. Several of the phase's claimed fixes are also weaker than documented: the GeoJSON race guard doesn't actually prevent the race, the dark-tile fix is likely a no-op, and two test suites provide false-green coverage of the code they claim to pin.

## Critical Issues

### CR-01: Country NAME persisted as canonical ISO countryCode — corrupts the 08-02 pipeline

**File:** `TripTracker/Features/Capture/AddPlaceConfirmView.swift:220` (root cause spans `TripTracker/Features/Capture/AddPlaceViewModel.swift:156` and `TripTracker/Services/PlaceLookupService.swift:30`)
**Issue:** `performSave` passes `isoCountryCode: result.country`. `PlaceLookupResult.country` is populated from `item.placemark.country` (AddPlaceViewModel.swift:156), which is the localized full country **name** (e.g. `"United States"`), not the ISO 3166-1 alpha-2 code. `MKPlacemark.isoCountryCode` is never captured. Consequences for every manually saved place with placemark hints:
1. `RegionResolver.resolve` step 1/2 returns `countryCode: isoCountryCode ?? "US"` → `"United States"` is persisted into `SavedPlace.countryCode`, a field documented as ISO alpha-2 (SchemaV4.swift:58-60) and synced via CloudKit.
2. `computeStats` `countriesVisited` (TrackingStats.swift:65-67) now double-counts one country when the DB mixes manual saves (`"United States"`) and URL-import saves that went through the reverse geocoder (`"US"`).
3. `RegionCatalog.geoJSONCountryName(forCode: "UNITED STATES")` returns nil (RegionResolver.swift:349-351) → Passport country fill silently missing for manually saved places — the exact defect 08-02 set out to fix, now reintroduced on the primary capture path.
This is persisted, cloud-synced data corruption that will require a cleanup pass the longer it ships.
**Fix:**
```swift
// PlaceLookupService.swift — add the code alongside the display name:
/// ISO 3166-1 alpha-2 code (MKPlacemark.isoCountryCode). Canonical hint for RegionResolver.
var isoCountryCode: String? = nil

// AddPlaceViewModel.search — capture it:
country: item.placemark.country,
isoCountryCode: item.placemark.isoCountryCode,

// AddPlaceConfirmView.performSave:
isoCountryCode: result.isoCountryCode
```
Also consider a defensive guard in `RegionResolver.resolve`: reject `isoCountryCode` hints longer than 2 characters.

### CR-02: Unregistered annotation-view dequeue — crash on first park pin render

**File:** `TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift:122-128` (and `TripTracker/Features/Tracking/TrackingMapView.swift:105-130`)
**Issue:** `viewFor annotation` calls `dequeueReusableAnnotationView(withIdentifier: "park", for: parkAnnotation)`. Per Apple's documentation, the two-argument `for:` variant **requires** a prior `register(_:forAnnotationViewWithReuseIdentifier:)` call and raises an NSException for an unregistered identifier. No `register(` call exists anywhere in the TripTracker target (verified by grep), and `TrackingMapView.makeUIView` does not register `"park"`. The `as? MKMarkerAnnotationView ?? MKMarkerAnnotationView(...)` fallback suggests the author intended the single-argument `dequeueReusableAnnotationView(withIdentifier:)` variant, which returns nil instead of throwing — the two APIs were conflated. This crashes the Passport tab the first time a park annotation is rendered (i.e., as soon as the NPS cache is populated and a park pin comes on screen). If the app has not yet crashed in testing, it is because park annotations were empty (NPS fetch failing on DEMO_KEY/simulator), which masks the bug, not absence of it.
**Fix:**
```swift
// TrackingMapView.makeUIView, before returning mapView:
mapView.register(
    MKMarkerAnnotationView.self,
    forAnnotationViewWithReuseIdentifier: "park"
)
```
or switch to the nil-returning single-argument dequeue variant that the existing `?? MKMarkerAnnotationView(...)` fallback was written for.

### CR-03: scenePhase drain silently discards an in-progress import (data loss of a captured share)

**File:** `TripTracker/App/RootView.swift:65-69`
**Issue:** Every transition to `.active` unconditionally executes `pendingImportURL = importQueueManager.dequeueFirst()`. Two failure modes while an `ImportConfirmView` sheet is presented (its URL was already dequeued from the App Group queue):
1. Queue is empty → `pendingImportURL` becomes nil → the sheet is dismissed mid-review and the shared URL is gone from both the queue and the UI. Backgrounding is routine (app switcher, phone call, share-sheet round trip), so a user who shares a TikTok, gets interrupted, and returns loses the capture with no feedback — a direct hit on the "capture must be fast/reliable" core-loop constraint.
2. Queue is non-empty → the currently displayed URL is replaced by the next one; the first is silently dropped.
**Fix:**
```swift
.onChange(of: scenePhase) { _, newPhase in
    if newPhase == .active && pendingImportURL == nil {
        pendingImportURL = importQueueManager.dequeueFirst()
    }
}
```

## Warnings

### WR-01: Non-US administrative areas that collide with USPS codes are counted as US states

**File:** `TripTracker/Services/RegionResolver.swift:404-412` and `TripTracker/Services/RegionResolver.swift:86-91`
**Issue:** Step 1 of `resolve` accepts any 2-letter `administrativeArea` found in the USPS table without checking the country. Foreign subdivisions collide: Western Australia (`"WA"`), Brazilian states Maranhão (`"MA"`), Pará (`"PA"`), Mato Grosso (`"MT"`), Mato Grosso do Sul (`"MS"`), Santa Catarina (`"SC"`), Alagoas (`"AL"`). Saving a place in Perth persists `stateCode: "WA"` — Washington state gets a teal fill and `statesVisited` increments. `MapKitReverseGeocoder.reverseGeocode` (lines 86-91) has the same flaw: it resolves `resolvedState` from `administrativeArea` without gating on `isoCountryCode == "US"`. Worse, step 1 then defaults `countryCode: isoCountryCode ?? "US"`, so a hint-less foreign place with a colliding code is also recorded as being in the US.
**Fix:** In both locations, only resolve a `stateCode` when the country is known to be US (or unknown):
```swift
let isUS = (isoCountryCode == nil || isoCountryCode?.uppercased() == "US")
if isUS, let admin = administrativeArea, admin.count == 2,
   RegionCatalog.isValidStateCode(admin) { ... }
```
In `MapKitReverseGeocoder`, gate on `rawISO == "US"` before mapping `rawAdmin` to a state code.

### WR-02: QuickActionPill positioned by a false 216pt constant — overlaps the sheet on large devices

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:226-233`
**Issue:** `.padding(.bottom, 216) // 200pt peek height + 16pt gap` — but the sheet's peek height is not 200pt; it is `screenHeight * 0.25` (BottomSheetView.swift:96). On an iPhone Pro Max (932pt) peek ≈ 233pt, so the pill (bottom edge at 216pt) renders partially behind/overlapping the sheet header. On an iPhone SE-class height (667pt) peek ≈ 167pt, leaving the pill floating ~49pt above the sheet. QuickActionPill layout was one of this phase's named audit items and the fix does not hold across device sizes.
**Fix:** Compute the padding from the same geometry the sheet uses: `geometry.size.height * 0.25 + theme.spacing.l` via a `GeometryReader`, or hoist the peek fraction into a shared constant consumed by both the sheet and the pill.

### WR-03: scheduleGeoJSONLoad cancellation is ineffective — the WR-06 race it claims to fix persists

**File:** `TripTracker/Features/Tracking/TrackingViewModel.swift:273-278` and `200-227`
**Issue:** `scheduleGeoJSONLoad` cancels the prior task, but `loadGeoJSON` never checks `Task.isCancelled`. Task cancellation in Swift is cooperative: the cancelled task continues through its awaits (unless `GeoJSONLoader` internally throws on cancellation) and still executes `visitedPolygons = statePolygons + countryPolygons` at line 226. On rapid mark/unmark, a stale cancelled load can complete *after* the newer load and overwrite `visitedPolygons` with outdated fills — exactly the non-deterministic state the comment says is prevented.
**Fix:**
```swift
// end of loadGeoJSON:
guard !Task.isCancelled else { return }
visitedPolygons = statePolygons + countryPolygons
```
(and ideally check cancellation between the two loader awaits).

### WR-04: Count-based onChange misses membership changes for visited places — same bug class already fixed for parks

**File:** `TripTracker/Features/Tracking/TrackingView.swift:256-270` vs `274`
**Issue:** The parks observer was deliberately changed to observe the full array ("Use the full array (not just .count) so membership changes … trigger a rebuild even when the count stays the same (CR-05)"), but the places observer still watches `visitedPlaces.count`. If membership or a place's `stateCode` changes without a count change (e.g. one place unmarked while another is marked before the next render, or a visited place's location edited), the GeoJSON fill set goes stale until the tab's one-shot `.task` — which never re-runs because TabView keeps the view alive. `completedTrails.count` (line 281) is count-based too, though it only drives stats which are re-read from the context anyway.
**Fix:** Observe a value that reflects membership: `.onChange(of: visitedPlaces.map(\.stateCode))` or the derived `Set` of codes, mirroring the parks fix.

### WR-05: regionLabel majority rule is ≥50%, not >50%, and breaks ties nondeterministically

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:104-108`
**Issue:** The doc comment (three times) says the header is hidden when "no single region accounts for **more than** 50% of visible pins", but the guard is `topCount * 2 >= visible.count` — a ≥ comparison. With 2 Utah + 2 Arizona pins visible, `regionCounts.max(by:)` picks an arbitrary dictionary winner and the guard passes (2*2 >= 4), so the header confidently displays whichever region hashing happened to favor, and can flip between runs. Additionally, `visible.count` includes pins with nil `region` while `regionCounts` excludes them, so the denominator semantics are ambiguous.
**Fix:** Use `topCount * 2 > visible.count` to match the documented contract (a strict majority is also inherently tie-proof), and decide explicitly whether nil-region pins belong in the denominator.

### WR-06: `.preferredColorScheme(colorScheme)` on the Map is a scene-wide no-op — dark-tile fix likely ineffective

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:157-161`
**Issue:** `preferredColorScheme` is an upward-flowing *preference* that applies to the entire presentation, not a scoped modifier for the Map subtree. The value written is `@Environment(\.colorScheme)` — i.e., the already-resolved scheme produced by the WindowGroup-level `.preferredColorScheme(themeManager.mode.preferredColorScheme)` (TripTrackerApp.swift:59). Re-asserting the current value changes nothing the Map didn't already inherit, so item 8 of the audit ("dark map tiles under manual dark override") is most likely not actually fixed by this line; if the tiles render dark now, they did before. Side risk: a leaf view overriding the scene-wide preference will silently fight any future per-screen scheme logic.
**Fix:** Verify the defect on device with a manual Dark override. If tiles genuinely stay light, scope the fix to the map: `.colorScheme(colorScheme)` / `.environment(\.colorScheme, ...)` on the `Map` view, or use `.mapStyle(.standard(...))` configuration — and remove the scene-wide preference from this leaf view either way.

### WR-07: Interactive sheet dismissal skips onDismiss — import FIFO queue stalls

**File:** `TripTracker/App/RootView.swift:102-111`
**Issue:** The FIFO continuation (`pendingImportURL = importQueueManager.dequeueFirst()`) lives in a closure passed *into* `ImportConfirmView`, which only calls it from its Cancel button or after a successful save. If the user swipes the sheet down (interactive dismissal), the `item:` binding is nilled by SwiftUI but the closure never runs — queued imports sit undrained until the next scenePhase activation. Combined with CR-03's guard fix, they could sit indefinitely.
**Fix:** Use the sheet's own dismissal hook, which fires for every dismissal path:
```swift
.sheet(item: $pendingImportURL, onDismiss: {
    pendingImportURL = importQueueManager.dequeueFirst()
}) { url in ... }
```

### WR-08: save() drops locality/region/country — Region header can never appear for newly captured places

**File:** `TripTracker/Features/Capture/AddPlaceViewModel.swift:223-233`
**Issue:** `PlaceLookupResult` carries `locality`, `region`, and `country`, and the SavedPlace model has matching display fields, but `save()` constructs `SavedPlace` with only `stateCode`/`countryCode` — the display fields are silently discarded. `regionLabel(for:)` (SavedPlacesMapView.swift:102) keys the Map's RegionHeaderOverlay off `place.region`; since no capture path populates it, the majority-region header is dead for every manually saved place. The 08-02 plan kept `region` "for display" (per the tests' own comments) while making the canonical codes drive stats — but nothing writes the display value.
**Fix:** Thread the placemark display fields through `save()` and into the `SavedPlace` initializer (`locality:`, `region: administrativeArea`, `country:`), alongside the canonical codes.

### WR-09: MultiDaySetup location search — no cancellation/debounce, stale-result races, and stored MKMapItems against project rule

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:371-385` and `123`
**Issue:** Every keystroke spawns an unstructured `Task` running a fresh `MKLocalSearch` with (a) no cancellation of the prior request, so out-of-order completion lets a stale response overwrite newer results; (b) `try? await search.start()` swallowing all errors; (c) `isSearching` toggled by overlapping tasks so it can read `false` while a request is in flight. Additionally `MultiDaySetupViewModel.searchResults: [MKMapItem]` stores non-Sendable `MKMapItem`s in observable state — the exact pattern the codebase's own AddPlaceViewModel documents as forbidden ("MKMapItem is NOT Sendable — never store or return it") and was specifically rewritten to avoid. The 08 fix addressed the re-search loop (`shouldSearch`) but left the racy transport underneath it.
**Fix:** Mirror the AddPlaceViewModel pattern: keep a `searchTask: Task<Void, Never>?`, cancel it before starting a new search, map `MKMapItem → PlaceLookupResult` immediately, and store only the Sendable results.

### WR-10: Sign in with Apple failures are silently swallowed (two surfaces)

**File:** `TripTracker/App/SyncStatusBanner.swift:51-56`; `TripTracker/Features/Settings/SettingsView.swift:119-124`
**Issue:** Both SIWA `onCompletion` handlers pattern-match only `.success`. On `.failure` (network error, canceled mid-flow after auth sheet, credential error) nothing happens: no error message, no state change. The user taps "Sign In", the sheet closes, and the app looks exactly as if they never tapped — with the "sign in to sync" banner still nagging. Duplicated identically in two files (also a DRY smell — extract a shared handler).
**Fix:** Handle `.failure`: surface a transient error state on `SyncStatusManager` (ignoring `ASAuthorizationError.canceled`), e.g. `case .failure(let error) where (error as? ASAuthorizationError)?.code != .canceled: syncStatusManager.signInError = ...`.

### WR-11: dragOffset reset outside the state animation — visible jump on drag release

**File:** `TripTracker/Features/Map/BottomSheetView.swift:126-143`
**Issue:** `onEnded` animates `state = newState` inside `withAnimation`, then resets `dragOffset = 0` *outside* it. `targetOffset` (line 105) depends on both values, so the offset contribution from `dragOffset` snaps to zero in an unanimated transaction while the `state` contribution animates — producing a visible jump-then-settle at the moment of release, worst after long drags. This undermines the 08-03 drag-feel fix on the exact interaction it repaired.
**Fix:** Move both mutations into one animated transaction:
```swift
withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
    state = newState
    dragOffset = 0
}
```
(and the plain assignments together in the `reduceMotion` branch).

### WR-12: updateUIView wipes and re-adds all overlays/annotations on every SwiftUI update

**File:** `TripTracker/Features/Tracking/TrackingMapView.swift:142-149`
**Issue:** `updateUIView` runs on every render of TrackingView — sheet drag (`sheetState`), Parks/Trails tab switch, toggle flips, theme changes. Each invocation removes and re-adds every polygon and annotation even when inputs are unchanged. Correctness consequences (not merely perf): an open pin callout (`canShowCallout = true`) is dismissed the instant any unrelated state changes — e.g. the user taps a park pin, then nudges the sheet, and the callout vanishes; pin selection state can never survive a render.
**Fix:** Guard the swaps on actual input changes, e.g. cache the last-applied polygon/annotation identity (count + object identity, or a token incremented by the view model alongside data changes) in the coordinator and only swap when it differs.

### WR-13: False-green test coverage for the 08-01/08-03 fixes

**File:** `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift:13-56`; `TripTrackerTests/NavigationTests/MapNavigationTests.swift:28-88`; `TripTrackerTests/TrackingTests/RegionResolverTests.swift:24-41`
**Issue:** Three suites assert less than they claim, giving false confidence in exactly the areas this phase repaired:
1. **BottomSheetInsetTests** defines *private local copies* of `bottomSheetTargetOffset` and `bottomSheetSnapState` ("no production dependency" by its own admission) and tests those. The production functions in BottomSheetView.swift can regress arbitrarily and every test stays green. Project memory explicitly flags false-green test patterns as a known trap in this codebase.
2. **MapNavigationTests** exercises `selectPlaceForNavigation`, which is the identity function (`func selectPlaceForNavigation(_ place: SavedPlace) -> SavedPlace { place }`). Assertions like `target === place` are tautologies that cannot fail; the actual 08-01 race (transaction separation between `navigationTarget` and `selectedPlace`) is untested and untestable through this function.
3. **RegionResolverTests.resolveWith2LetterAdminAreaSkipsGeocoder** declares `var callCount = 0` and `var countingMock` (both unused — compiler warnings) and never asserts the geocoder was not invoked, despite the test name promising exactly that.
**Fix:** (1) Delete the local mirrors and `@testable import TripTracker` to test the production free functions directly (they are file-level precisely to be testable). (2) Either delete the tautological suite or replace it with a test of the real observable contract. (3) Give `MockReverseGeocoder` a call counter (e.g. via a `Mutex<Int>` or class-based mock) and assert `callCount == 0`.

### WR-14: Sign-out claims and "iCloud Sync: Active" indicator misrepresent CloudKit behavior

**File:** `TripTracker/Features/Settings/SettingsView.swift:89-114`
**Issue:** The Account section shows "iCloud Sync: Active" iff `appleUserID != nil`, and the sign-out comment asserts "CloudKit sync will pause until the user signs back in." Neither is true: SwiftData's CloudKit sync (`cloudKitDatabase: .automatic`) is keyed to the device's iCloud account, not to SIWA. Sync runs while signed out of SIWA and would not run for a SIWA-signed-in user whose iCloud/CloudKit is unavailable — the state `SyncStatusManager.iCloudUnavailable` itself models. Users get an authoritative-looking sync indicator that reflects the wrong variable.
**Fix:** Key the "iCloud Sync" row off CloudKit account status (the `CKAccountChanged`-driven state SyncStatusManager already tracks), and reword the sign-out copy — or actually gate sync/UI on the combined state if SIWA is meant to be a sync prerequisite.

### WR-15: POI mapping built on nonexistent MKPointOfInterestCategory raw values — several inferences unreachable

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:54-95`
**Issue:** The 08-04 inference switch matches raw strings, many of which do not correspond to real `MKPointOfInterestCategory` constants in any published SDK (through iOS 18; verify against iOS 26): `MKPOICategoryTrail`, `MKPOICategoryNature`, `MKPOICategoryStateOrProvincialPark`, `MKPOICategoryForestOrReserve`, `MKPOICategoryCoffeeShop`, `MKPOICategoryBar`, `MKPOICategoryFoodAndDrink`, `MKPOICategoryHostel`, `MKPOICategoryLodging`, `MKPOICategoryBedAndBreakfast`, `MKPOICategoryLookout`, `MKPOICategoryScenicPoint`, `MKPOICategoryViewpoint`, `MKPOICategoryObservatory`, `MKPOICategoryEntertainment`, `MKPOICategoryArts`. Every `.viewpoint` case is fabricated, so `.viewpoint` can never be inferred (the substring fallback has no viewpoint branch either) — a scenic-overlook save will default to `.other` despite the feature claiming coverage. Real categories that plausibly matter are absent (`MKPOICategoryBeach`, `MKPOICategoryLandmark`, `MKPOICategoryMarina`, `MKPOICategoryCastle`). The unit tests only exercise categories that happen to be real, so the dead arms are invisible to CI.
**Fix:** Rebuild the table from actual SDK constants — reference them as `MKPointOfInterestCategory.nationalPark.rawValue` etc. instead of hand-typed strings so the compiler catches phantom cases; delete arms that cannot compile.

### WR-16: Import flow ignores the phase's own POI inference and region hints on re-search

**File:** `TripTracker/Features/Capture/ImportConfirmView.swift:106-115` and `410-421`
**Issue:** When the user re-searches inside ImportConfirmView, `PlaceSearchView` returns a full `PlaceLookupResult` — including `poiCategoryRaw`, `region`, and `country` — but the handler keeps only name and coordinate. Consequences: (a) `selectedType` stays at the `.activity` default even when the user just picked "Zion National Park" (the 08-04 inference applies only in AddPlaceConfirmView); (b) `performSave` passes `administrativeArea: nil, isoCountryCode: nil`, forcing a reverse-geocode network round trip for hints that were sitting in the selected result. Inconsistent behavior between the two capture confirm screens for the same user action. Also, `nearbyDuplicate`/`showDuplicateWarning` are not cleared when the coordinate changes via re-search, so a stale duplicate warning for the old location can remain on screen.
**Fix:** In the re-search completion, capture `result.poiCategoryRaw → placeType(forPOICategoryRaw:)` into `selectedType`, retain `result.region`/ISO code (per CR-01 fix) in `@State` and pass them to `save()`; reset `nearbyDuplicate = nil; showDuplicateWarning = false` whenever `selectedCoordinate` changes.

## Info

### IN-01: KMZ open path — synchronous file read/parse on the main actor with silent failure

**File:** `TripTracker/App/RootView.swift:78-95`
**Issue:** `Task { ... }` inside a `@MainActor` body inherits the main actor, so `Data(contentsOf:)` plus `KMZParser().parse` run on the main thread — a large KMZ will hitch the UI. The catch block sets state to nil with no user-facing error; a failed import looks like nothing happened.
**Fix:** Move read+parse into a detached task or the parser's own actor; surface a lightweight error alert/banner on parse failure.

### IN-02: Dead always-true guard in search result mapping

**File:** `TripTracker/Features/Capture/AddPlaceViewModel.swift:143-145`
**Issue:** `guard let lat = item.placemark.coordinate.latitude as Double?` — `CLLocationDegrees` is a non-optional `Double`; the conditional cast always succeeds, so the guard is dead code implying a nullability that doesn't exist. If invalid coordinates are the concern, check `CLLocationCoordinate2DIsValid`.
**Fix:** Replace with direct assignment (and optionally a `CLLocationCoordinate2DIsValid(item.placemark.coordinate)` filter).

### IN-03: App-wide retroactive `Identifiable` conformance on URL

**File:** `TripTracker/App/RootView.swift:131-133`
**Issue:** `extension URL: @retroactive Identifiable` gives every `URL` in the app `absoluteString` identity — a global side effect declared for one `.sheet(item:)` call site, and a future-SDK conflict risk if Foundation ever adds the conformance.
**Fix:** Wrap the pending import in a small `struct PendingImport: Identifiable { let id: String; let url: URL }` local to RootView.

### IN-04: fileExporter fallback can export an empty document

**File:** `TripTracker/Features/Settings/SettingsView.swift:308`
**Issue:** `document: exportDocument ?? BackupDocument(data: Data())` — if the state race ever presents the exporter with `exportDocument == nil`, the user saves a 0-byte "backup" with no error. The button guard makes this unlikely but the fallback codifies a bad outcome.
**Fix:** Keep `isShowingExporter` derivable only when `exportDocument != nil`, or fail the export callback when data is empty.

### IN-05: DEBUG seed reports success even when seeding fails

**File:** `TripTracker/Features/Settings/SettingsView.swift:265-269`
**Issue:** `try? await seeder.seed500Places()` swallows errors, then unconditionally sets "Seeded 500 places (…)". DEBUG-only, but a failed seed shows a success message (and `?? 500` fabricates a count).
**Fix:** `do/catch` and set a failure message on error.

### IN-06: Misleading tuple parameter names in stateNameToCode

**File:** `TripTracker/Services/RegionResolver.swift:179-181`
**Issue:** `stateCodeToGeoJSONName.map { (v, k) in (k.lowercased(), v) }` — the first tuple element is the *key* (code) and the second the *value* (name), so `v` holds the key and `k` the value. The result is correct, but the names are inverted and will mislead the next editor.
**Fix:** Rename to `{ (code, name) in (name.lowercased(), code) }`.

### IN-07: `nonisolated(unsafe)` on RegionCatalog is unnecessary

**File:** `TripTracker/Services/RegionResolver.swift:117-118`
**Issue:** All members are `static let` constants of Sendable value types (`[String: String]`), which Swift 6 already treats as concurrency-safe. The `unsafe` annotation suppresses checking it doesn't need and normalizes an escape hatch.
**Fix:** Remove `nonisolated(unsafe)`.

### IN-08: filterMustInclude misused as a per-element predicate

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:230-236`
**Issue:** `allPlaces.filter { filterMustInclude(names: [place.name], query: ...).isEmpty == false }` wraps each name in a single-element array to reuse a list-filtering helper as a boolean predicate — obscures intent and allocates per row inside `body`.
**Fix:** Add/use a `matchesFilter(name:query:) -> Bool` helper (which the list version can also use).

### IN-09: Hard-coded 49pt tab bar height

**File:** `TripTracker/Features/Tracking/TrackingView.swift:96`
**Issue:** `bottomInset: 49 + geo.safeAreaInsets.bottom` bakes in the classic UIKit tab bar height. iOS 26's floating tab bar chrome is not guaranteed to be 49pt across size classes/devices; if it drifts, the sheet resting position silently regresses again (the very NAV-04 defect this fixed).
**Fix:** Derive the inset from geometry (e.g. compare the tab-content safe area against the screen bounds) or centralize the constant with a comment tying it to a measured value per OS release.

### IN-10: Capture-flow dependency defined inside a Planner view file

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:54` (consumed at `TripTracker/Features/Capture/AddPlaceConfirmView.swift:48`)
**Issue:** `placeType(forPOICategoryRaw:)` now has two real consumers in two different features. Per CLAUDE.md §2 ("Promote shared code only when it has two real consumers" — it now does), it should not live in a Planner view file that the Capture feature must import from.
**Fix:** Move it to `Services/` or a shared `Core/` mapping file (natural companion to `PlaceLookupService.swift`) when applying the WR-15 rework.

---

_Reviewed: 2026-07-05T14:54:06Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
