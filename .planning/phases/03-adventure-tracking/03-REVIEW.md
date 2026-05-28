---
phase: 03-adventure-tracking
reviewed: 2026-05-28T00:00:00Z
depth: standard
files_reviewed: 54
files_reviewed_list:
  - TripTracker/App/RootView.swift
  - TripTracker/App/TripTrackerApp.swift
  - TripTracker/Core/FilterState.swift
  - TripTracker/Core/SyncStatus.swift
  - TripTracker/Core/SyncStatusManager.swift
  - TripTracker/Features/Capture/AddPlaceConfirmView.swift
  - TripTracker/Features/Capture/AddPlaceView.swift
  - TripTracker/Features/Capture/AddPlaceViewModel.swift
  - TripTracker/Features/Capture/PlaceSearchView.swift
  - TripTracker/Features/Map/BottomSheetView.swift
  - TripTracker/Features/Map/FilterChipRow.swift
  - TripTracker/Features/Map/PlaceCardView.swift
  - TripTracker/Features/Map/SavedPlacesMapView.swift
  - TripTracker/Features/Places/PlaceDetailView.swift
  - TripTracker/Features/Places/PlacesView.swift
  - TripTracker/Features/Settings/SettingsView.swift
  - TripTracker/Features/Tracking/GeoJSONLoader.swift
  - TripTracker/Features/Tracking/GlobeOverlayCoordinator.swift
  - TripTracker/Features/Tracking/ParkDetailSheet.swift
  - TripTracker/Features/Tracking/ParksListView.swift
  - TripTracker/Features/Tracking/StatChipView.swift
  - TripTracker/Features/Tracking/StatsView.swift
  - TripTracker/Features/Tracking/TrackingMapView.swift
  - TripTracker/Features/Tracking/TrackingStats.swift
  - TripTracker/Features/Tracking/TrackingView.swift
  - TripTracker/Features/Tracking/TrackingViewModel.swift
  - TripTracker/Features/Tracking/TrailDetailSheet.swift
  - TripTracker/Features/Tracking/TrailsListView.swift
  - TripTracker/Models/PlaceEnums.swift
  - TripTracker/Models/SchemaV1.swift
  - TripTracker/Models/SchemaV2.swift
  - TripTracker/Models/TrackingEnums.swift
  - TripTracker/Services/ImportService.swift
  - TripTracker/Services/NPSDataActor.swift
  - TripTracker/Services/PlaceLookupService.swift
  - TripTracker/Services/PlannerEngine.swift
  - TripTracker/Services/TrailSeedLoader.swift
  - TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift
  - TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift
  - TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift
  - TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift
  - TripTrackerTests/CoreSaveLoopTests/ViewportPredicateTests.swift
  - TripTrackerTests/FoundationTests/SIWAFlowTests.swift
  - TripTrackerTests/FoundationTests/SchemaV1Tests.swift
  - TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift
  - TripTrackerTests/Mocks/MockImportService.swift
  - TripTrackerTests/Mocks/MockNPSService.swift
  - TripTrackerTests/Mocks/MockPlaceLookupService.swift
  - TripTrackerTests/Mocks/MockPlannerEngine.swift
  - TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift
  - TripTrackerTests/TrackingTests/MarkVisitedTests.swift
  - TripTrackerTests/TrackingTests/NPSParserTests.swift
  - TripTrackerTests/TrackingTests/SchemaV2Tests.swift
  - TripTrackerTests/TrackingTests/StatsComputationTests.swift
  - TripTrackerTests/TrackingTests/TrailSeedLoaderTests.swift
findings:
  critical: 6
  warning: 9
  info: 4
  total: 19
status: fixed
fixed_at: 2026-05-28T00:00:00Z
resolutions:
  CR-01: "Fixed — aligned FilteredPlaceListContent predicate with MapPlaceListContent pattern; removed allCases expansion, used empty-array short-circuit"
  CR-02: "Fixed — insertParks guards empty array before delete, propagates delete error instead of silencing with try?"
  CR-03: "Fixed — replaced string interpolation URL construction with URLComponents so apiKey is percent-encoded"
  CR-04: "Fixed — GeoJSONLoader promoted to stored property on TrackingViewModel so per-resource cache persists across loadGeoJSON calls"
  CR-05: "Fixed — changed .onChange(of: visitedParks.count) to .onChange(of: visitedParks) so membership changes trigger annotation rebuild"
  CR-06: "Fixed — save() validates trimmedName.count (not name.count) and stores trimmedName in SavedPlace"
  WR-01: "Fixed — status cleared to nil only when it is still .synced after the sleep window"
  WR-02: "Fixed — loadVisitedOverlays populates actor cache via loadAllOverlays on first call to avoid repeated GeoJSON re-parse"
  WR-03: "Fixed — filterByViewport handles antimeridian-crossing regions with minLon > maxLon guard"
  WR-04: "Fixed — removed misleading await from synchronous TrailSeedLoader.loadSeedData() call"
  WR-05: "Fixed — MockNPSService changed to final class so callCount can be incremented without mutating; callCount += 1 added"
  WR-06: "Fixed — added scheduleGeoJSONLoad() to TrackingViewModel that cancels prior geoJSONTask; TrackingView uses it instead of bare Task {}"
  WR-07: "Fixed — save() returns Bool; AddPlaceConfirmView.performSave guards onSave() on the return value"
  WR-08: "Fixed — PlaceDetailView uses local nameText buffer with onSubmit validation matching sourceURLText pattern"
  WR-09: "Fixed — removed propertiesToFetch from computeStats and updated comment to reflect that SwiftData returns full objects regardless"
  IN-01: "Skipped — Info severity, out of scope for this fix run"
  IN-02: "Skipped — Info severity, out of scope for this fix run"
  IN-03: "Skipped — Info severity, out of scope for this fix run"
  IN-04: "Skipped — Info severity, out of scope for this fix run"
---

# Phase 03: Code Review Report

**Reviewed:** 2026-05-28
**Depth:** standard
**Files Reviewed:** 54
**Status:** issues_found

## Summary

This review covers the Phase 03 adventure tracking implementation: TrackingViewModel, TrackingMapView/GlobeOverlayCoordinator, GeoJSONLoader, NPSDataActor, TrailSeedLoader, SchemaV2, TrackingStats/free functions, and the supporting UI layer (ParksListView, TrailsListView, StatsView, StatsChipView, ParkDetailSheet, TrailDetailSheet, TrackingView). The Phase 02 carry-over files (Capture, Map, Places, Settings, Core, App) were also read since they are in the diff scope.

Six critical issues were found. Four are behavioral correctness bugs that will produce wrong results in ordinary use (filter logic, stat counting, annotation state, visited-overlays not refreshing on place-unmark). One is a data-loss window (NPS cache delete-before-insert has no rollback). One is a URL injection risk in the NPS URL builder. Nine warnings cover edge-case correctness, missing validation, and missing test coverage. Four info items flag dead code and cosmetic issues.

---

## Critical Issues

### CR-01: FilteredPlaceListContent predicate silently hides all unvisited places when showVisited AND showUnvisited are both true

**File:** `TripTracker/Features/Places/PlacesView.swift:108-115`

**Issue:** The `#Predicate` in `FilteredPlaceListContent.init` is structurally different from the one in `MapPlaceListContent.init` in `SavedPlacesMapView.swift`. In `FilteredPlaceListContent`, the `showVisited` branch matches `statusRaw == "visited"` and the `showUnvisited` branch matches `statusRaw == "saved" || statusRaw == "planned"`. When both toggles are true the predicate expands to:

```
(true && statusRaw == "visited") || (true && (statusRaw == "saved" || statusRaw == "planned"))
```

This is actually correct on its face, but it **permanently excludes all places whose `statusRaw` is `"archived"`** because `"archived"` matches neither the visited branch nor the unvisited branch. More seriously, `MapPlaceListContent` uses the inverse pattern — `showUnvisited ? true : statusRaw == "visited"` — which correctly shows everything when both toggles are on, but `FilteredPlaceListContent` hardcodes the status values instead and will silently drop `archived` places regardless of filter state. The two implementations are also inconsistent with each other: the same FilterState produces different visible sets in the Map tab vs. the Places tab.

Additionally, the `FilteredPlaceListContent` predicate expands the empty-selection case by replacing with `allCases.map(\.rawValue)`. If a new `PlaceType` or `PlacePriority` case is added the predicate already picks it up because it expands to all cases. But the status check is hardcoded to only two raw strings and will silently break for any new status.

**Fix:** Align `FilteredPlaceListContent` with `MapPlaceListContent`'s predicate pattern, which is simpler and correct:

```swift
_places = Query(filter: #Predicate<SavedPlace> { place in
    (typeRaws.isEmpty || typeRaws.contains(place.typeRaw))
        && (priorityRaws.isEmpty || priorityRaws.contains(place.priorityRaw))
        && (showVisited ? true : place.statusRaw != "visited")
        && (showUnvisited ? true : place.statusRaw == "visited")
}, sort: \.name)
```

Remove the `allCases.map` expansion for types/priorities when the selection is empty; use the same empty-array short-circuit that `MapPlaceListContent` uses.

---

### CR-02: NPS cache delete-before-insert has no rollback — a network decode error after deletion permanently empties the park cache

**File:** `TripTracker/Services/NPSDataActor.swift:136-158`

**Issue:** `insertParks(_:)` calls `try? modelContext.delete(model: NationalPark.self)` to wipe the cache, then iterates and inserts fresh records. If `modelContext.save()` at line 158 throws (e.g., a SwiftData store error mid-write), the store is left with zero NationalPark records and the UI shows the empty-state forever. Even more dangerous: the caller `fetchAndCacheParks` calls `try insertParks(parks)` after `let parks = try Self.decodeParks(from: data)`. If `decodeParks` throws, the deletion never happens. But the actual delete is unconditional inside `insertParks` — so if `insertParks` is called externally (e.g., from a test with an empty array due to a bad response), the cache is wiped with nothing replacing it.

The `try?` on the delete suppresses any delete error, meaning the code silently ignores a failed wipe and proceeds to insert on top of potentially stale data. This is an inconsistent state.

**Fix:** Use a transactional pattern: only delete after a successful decode that produces at least one record, and only save once after all inserts:

```swift
func insertParks(_ parks: [NPSPark]) throws {
    guard !parks.isEmpty else { return }  // never wipe cache with nothing to replace it

    // Delete stale records
    try modelContext.delete(model: NationalPark.self)  // propagate error; don't use try?

    for park in parks {
        guard let lat = Double(park.latitude),
              let lon = Double(park.longitude) else { continue }
        let model = NationalPark()
        // ... populate
        modelContext.insert(model)
    }

    try modelContext.save()
}
```

Also fix the `try?` on delete to `try` so any store error is surfaced rather than silently ignored.

---

### CR-03: NPS API URL is built via string interpolation of an unchecked apiKey — potential URL injection

**File:** `TripTracker/Services/NPSDataActor.swift:114`

**Issue:** The NPS API URL is constructed as:

```swift
URL(string: "https://developer.nps.gov/api/v1/parks?limit=500&api_key=\(apiKey)")
```

`apiKey` comes from `Bundle.main.object(forInfoDictionaryKey: "NPS_API_KEY")` in `TrackingViewModel.fetchParksIfNeeded` (line 107) and falls back to `"DEMO_KEY"`. If an attacker can modify the Info.plist in a jailbroken environment or if a future code path provides an externally-sourced key, a specially crafted string (e.g., containing `&limit=1&evil=`) can override or inject additional query parameters. The `guard URL(string: ...)` check only rejects strings that produce a nil URL, not parameter-injected ones.

The CLAUDE.md constraint states "never commit API keys" and keys are read from Info.plist — a step in the right direction — but the interpolation is still unsafe.

**Fix:** Use `URLComponents` to construct the URL so query parameters are percent-encoded and cannot be injected:

```swift
var components = URLComponents(string: "https://developer.nps.gov/api/v1/parks")!
components.queryItems = [
    URLQueryItem(name: "limit", value: "500"),
    URLQueryItem(name: "api_key", value: apiKey)
]
guard let url = components.url else {
    throw NPSDataActorError.invalidURL
}
```

---

### CR-04: `loadGeoJSON` creates a new `GeoJSONLoader()` actor instance on every call — the per-resource cache is never reused across calls

**File:** `TripTracker/Features/Tracking/TrackingViewModel.swift:133`

**Issue:** `loadGeoJSON` does:

```swift
let loader = GeoJSONLoader()
```

`GeoJSONLoader` is an actor with an internal `cache: [String: [MKPolygon]]` dictionary. A new actor instance is constructed on every `loadGeoJSON` call. The cache is therefore instance-local and is discarded when the local `loader` variable goes out of scope. Every time the user marks a place visited (triggering the `.onChange(of: visitedPlaces.count)` closure in `TrackingView`), `loadGeoJSON` is called again, and the GeoJSON file is re-read from disk and re-decoded from scratch.

For `countries-50m.geojson` this is a large file (Natural Earth 50m is ~1–3 MB of JSON that produces hundreds of polygons). Repeated re-parses on every mark-visited action are unnecessary and will cause perceivable jank. Beyond performance, this violates the design intent documented in `GeoJSONLoader.swift` lines 16–17: "A per-resource cache avoids re-parsing the same file on repeated calls."

**Fix:** Promote the `GeoJSONLoader` instance to a stored property on `TrackingViewModel` so the cache persists across calls:

```swift
// In TrackingViewModel:
private let geoJSONLoader = GeoJSONLoader()

func loadGeoJSON(visitedRegions: Set<String>, visitedCountries: Set<String>) async {
    // Use self.geoJSONLoader instead of creating a new instance
    let statePolygons = visitedRegions.isEmpty ? [] :
        await geoJSONLoader.loadVisitedOverlays(forResource: "us-states-20m.geojson", matching: visitedRegions)
    let countryPolygons = visitedCountries.isEmpty ? [] :
        await geoJSONLoader.loadVisitedOverlays(forResource: "countries-50m.geojson", matching: visitedCountries)
    visitedPolygons = statePolygons + countryPolygons
}
```

Note: `loadVisitedOverlays` does not cache (it re-parses every call even on the same instance). The cache only applies to `loadAllOverlays`. This is a secondary issue — `loadVisitedOverlays` should also check the actor's cache before re-parsing.

---

### CR-05: `visitedParkAnnotations` array holds references to the same `ParkAnnotation` objects as `allParkAnnotations` — `isVisited` state on map pins becomes stale after unmark

**File:** `TripTracker/Features/Tracking/TrackingViewModel.swift:172-193`

**Issue:** In `buildParkAnnotations(from:)`, each `ParkAnnotation` is appended to `all` unconditionally, and if `park.isVisited` is true it is also appended to `visited`. Both arrays hold references to the same object:

```swift
all.append(annotation)
if park.isVisited {
    visited.append(annotation)
}
```

`allParkAnnotations = all` and `visitedParkAnnotations = visited` are then set.

When the user un-marks a park as visited via `ParkDetailSheet`, `park.isVisited` becomes `false` in the SwiftData model. The `.onChange(of: visitedParks.count)` in `TrackingView` fires and calls `buildParkAnnotations(from:)` again with the fresh park list. This correctly rebuilds the annotation arrays. However, the issue is that `TrackingMapView.updateUIView` calls `uiView.removeAnnotations(uiView.annotations)` followed by `uiView.addAnnotations(pins)`. If the count of visited parks does not change (e.g., the user changes a park's data in a way that does not affect `.count`), the onChange does not fire and the old annotations — which are reference-type objects — are still on the map with their stale `isVisited` state, causing incorrect tinting.

More concretely: when the `.onChange` trigger is `visitedParks.count`, a change that does not alter the count (not possible for visited parks since marking/unmarking changes the count) is safe, but the dependency on `.count` rather than the full array means an array of 3 parks that changes membership (one swapped out) would not trigger a rebuild.

The deeper issue is that `@unchecked Sendable` is applied to `ParkAnnotation` but the same object is simultaneously referenced in two arrays and potentially in `MKMapView`'s internal annotation management on the main thread. While `@MainActor` isolation on the view model prevents actual races here, the dual-ownership pattern is fragile.

**Fix:** Use `.onChange(of: visitedParks)` (the full array, not just `.count`) to catch membership changes:

```swift
.onChange(of: visitedParks) { _, _ in
    viewModel.recomputeStats(context: modelContext)
    let allParks = (try? modelContext.fetch(FetchDescriptor<NationalPark>())) ?? []
    viewModel.buildParkAnnotations(from: allParks)
}
```

This requires Swift 5.9+ (available on iOS 17+) with the two-argument closure form.

---

### CR-06: `AddPlaceViewModel.save()` validates `name.count <= 200` against the raw `name` parameter, not the trimmed string

**File:** `TripTracker/Features/Capture/AddPlaceViewModel.swift:161`

**Issue:** The save method does:

```swift
let trimmedName = name.trimmingCharacters(in: .whitespaces)
guard !trimmedName.isEmpty, name.count <= 200 else { return }
```

The length guard uses `name.count` (the untrimmed input) instead of `trimmedName.count`. A name consisting of 199 spaces plus one character passes the guard but `trimmedName` has length 1 and is non-empty — that is fine. However, the inverse is also true: a name with 195 actual characters surrounded by 10 spaces of padding (total 205) would fail the guard even though the trimmed name is 195 characters, which is valid. Worse, the `SavedPlace` model is then constructed with the raw `name` parameter (line 167: `name: name`), not `trimmedName`, so the stored name includes leading/trailing whitespace. This contradicts the documented behavior ("T-02-02-01: Reject empty or oversized names") and the comment in `AddPlaceConfirmView.performSave` which trims before calling `save`.

**Fix:**

```swift
let trimmedName = name.trimmingCharacters(in: .whitespaces)
guard !trimmedName.isEmpty, trimmedName.count <= 200 else { return }

// ...
let place = SavedPlace(
    name: trimmedName,  // store the trimmed value
    type: type,
    latitude: latitude,
    longitude: longitude
)
```

---

## Warnings

### WR-01: `SyncStatusManager.checkAccountStatus` sets `status = .synced` and then sleeps 2 seconds before clearing it — if `stop()` is called during the sleep, the status is never cleared

**File:** `TripTracker/Core/SyncStatusManager.swift:88-91`

**Issue:**

```swift
case .available:
    status = .synced
    try? await Task.sleep(for: .seconds(2))
    status = nil
```

The `try?` discards the `CancellationError` from `Task.sleep`. If the observation task is cancelled mid-sleep (via `stop()`), execution continues past the sleep and sets `status = nil`. This actually clears correctly in the cancellation case, but the issue is that `checkAccountStatus` is not itself wrapped in a task with cancellation checking — it is called directly via `await self?.checkAccountStatus()` inside the `observationTask`. The `try?` swallowing of the sleep cancellation means the code does `status = nil` correctly, but if in a future refactor the `try?` is changed to `try`, the cancellation propagates up and `status` stays `.synced` permanently.

More importantly, if the account status flips from `.available` back to `.noAccount` during the 2-second window (rare but possible), `checkAccountStatus` will set `status = .synced` and then unconditionally clear it to `nil`, missing the `.noAccount` case entirely.

**Fix:** Check cancellation and early-return, and check if the status is still `.synced` before clearing:

```swift
case .available:
    status = .synced
    try? await Task.sleep(for: .seconds(2))
    if status == .synced {  // only clear if no other path changed it
        status = nil
    }
```

---

### WR-02: `GeoJSONLoader.loadVisitedOverlays` re-parses the GeoJSON file from disk on every call — does not use the actor's cache

**File:** `TripTracker/Features/Tracking/GeoJSONLoader.swift:98-137`

**Issue:** `loadVisitedOverlays` reads `Bundle.main.url`, `Data(contentsOf:)`, and `MKGeoJSONDecoder().decode` on every call. The actor's `cache` dictionary is only populated by `loadAllOverlays`. The two methods are independent; `loadVisitedOverlays` never reads from or writes to `cache`. Every `loadGeoJSON` call from `TrackingView.onChange` will re-parse the full GeoJSON file, adding to the correctness problem described in CR-04.

**Fix:** Populate the cache inside `loadVisitedOverlays` as well, or better, decompose into a shared internal `decodeFeatures(resource:)` helper that is cached, from which both public methods filter.

---

### WR-03: `filterByViewport` does not handle antimeridian-crossing regions — the longitude bounding box breaks for regions spanning ±180°

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:41-46`

**Issue:** The bounding box logic computes `minLon` and `maxLon` as center ± span/2. When the map is centered near ±180° longitude (e.g., viewing Russia, Alaska, or Pacific islands), `minLon` can be less than -180 or `maxLon` can exceed +180. For example, a region spanning from 160°E to 200°E (which wraps to -160°W) would produce `minLon = 160, maxLon = 200`. The predicate `lon >= minLon && lon <= maxLon` would never match real longitude values, silently hiding all pins in the visible region.

**Fix:** Add antimeridian handling:

```swift
func filterByViewport(
    _ places: [SavedPlace],
    minLat: Double, maxLat: Double,
    minLon: Double, maxLon: Double
) -> [SavedPlace] {
    places.filter { place in
        guard let lat = place.latitude, let lon = place.longitude else { return false }
        guard lat >= minLat && lat <= maxLat else { return false }
        if minLon > maxLon {
            // Antimeridian crossing: lon is in [minLon, 180] OR [-180, maxLon]
            return lon >= minLon || lon <= maxLon
        }
        return lon >= minLon && lon <= maxLon
    }
}
```

---

### WR-04: `TrailSeedLoaderTests.trailJSONDecodes` calls `TrailSeedLoader.loadSeedData()` with `await` but the function is not `async`

**File:** `TripTrackerTests/TrackingTests/TrailSeedLoaderTests.swift:31`

**Issue:**

```swift
let trails = try await TrailSeedLoader.loadSeedData()
```

`TrailSeedLoader.loadSeedData()` is declared as:

```swift
nonisolated static func loadSeedData() throws -> [TrailSeedData]
```

It is a synchronous throwing function. Calling it with `await` is legal (Swift allows awaiting non-async functions) but misleading. The `async throws` on the test function (`async throws`) is there to support the await but the `await` on a sync function is a no-op and should be removed for clarity. This is not a compile error but is a misleading test that implies the function is async.

**Fix:**

```swift
@Test func trailJSONDecodes() throws {
    let trails = try TrailSeedLoader.loadSeedData()
    #expect(trails.count >= 50)
}
```

---

### WR-05: `MockNPSService.callCount` is declared but never incremented — the counter is permanently 0

**File:** `TripTrackerTests/Mocks/MockNPSService.swift:17`

**Issue:** `var callCount: Int = 0` is declared as a property but `fetchAndCacheParks` never increments it. Tests relying on `callCount` to verify that the fetch was called exactly once would silently pass even if the call was never made.

**Fix:** Increment in the stub:

```swift
mutating func fetchAndCacheParks(apiKey: String) async throws {
    callCount += 1
    if let error = stubbedError { throw error }
}
```

Note: `MockNPSService` is a `struct` so the mutation needs `mutating`. Alternatively, change to a `class` if tests need reference semantics for the counter.

---

### WR-06: `TrackingView.onChange(of: visitedPlaces.count)` does not reload GeoJSON overlays when a place is un-marked visited — the teal fill stays rendered for the de-visited state

**File:** `TripTracker/Features/Tracking/TrackingView.swift:187-197`

**Issue:** The `onChange` closure for `visitedPlaces.count` calls `viewModel.loadGeoJSON` with `visitedRegions` computed from the current `visitedPlaces` array. When a user un-marks a visited place, `visitedPlaces.count` decreases, the onChange fires, and `visitedRegions` is recomputed from the current (now smaller) array. This is correct in principle. However, there is no equivalent reload when `visitedParks.count` changes — parks are in a different model from visited places, but park visits do not contribute to the `visitedRegions`/`visitedCountries` set (they are based on `SavedPlace.region`/`.country`, not `NationalPark.states`). That is by design.

The actual gap is: if the user marks a place visited and then immediately un-marks it in rapid succession before the first `Task { await viewModel.loadGeoJSON(...) }` completes, there is a race where the second onChange fires before the first GeoJSON task finishes. The second task starts with the correct (reduced) `visitedRegions` set and sets `visitedPolygons`. Then the first task finishes and also sets `visitedPolygons` (with the state that includes the re-visited region). Depending on task scheduling, the final value of `visitedPolygons` is non-deterministic.

**Fix:** Cancel the previous GeoJSON task before starting a new one:

```swift
// In TrackingViewModel:
private var geoJSONTask: Task<Void, Never>?

func loadGeoJSONTask(visitedRegions: Set<String>, visitedCountries: Set<String>) {
    geoJSONTask?.cancel()
    geoJSONTask = Task {
        await loadGeoJSON(visitedRegions: visitedRegions, visitedCountries: visitedCountries)
    }
}
```

---

### WR-07: `AddPlaceConfirmView.performSave` calls `onSave()` unconditionally after `await viewModel.save(...)` — if `save` silently no-ops (nil context), the sheet dismisses without saving

**File:** `TripTracker/Features/Capture/AddPlaceConfirmView.swift:201-202`

**Issue:**

```swift
await viewModel.save(name: name, type: selectedType, latitude: lat, longitude: lon)
onSave()
```

`AddPlaceViewModel.save` has a guard that returns early when `context` is nil:

```swift
guard let context else { return }
```

This no-op path occurs if the ViewModel was initialized with `nonisolated init()` (no context), which happens transiently in `AddPlaceView` before the `.task` block fires to inject the context. If the user taps "Save Place" extremely fast before `.task` completes, `viewModel.context` is nil, `save` silently returns, and then `onSave()` is called, dismissing the sheet with no data persisted. The user sees the sheet close with no confirmation that the save failed.

**Fix:** Return a `Bool` or `throw` from `save` to indicate success:

```swift
func save(...) async -> Bool {
    guard let context else { return false }
    // ...
    return true
}
```

In `performSave`:
```swift
let saved = await viewModel.save(...)
if saved { onSave() }
```

---

### WR-08: `PlaceDetailView` binds the name field directly to `place.name` with no validation — an empty name can be persisted

**File:** `TripTracker/Features/Places/PlaceDetailView.swift:39`

**Issue:**

```swift
TextField("Name", text: $place.name)
```

`$place.name` is a direct binding to the SwiftData model. The user can clear the name field and SwiftData autosaves the empty string. There is no `.onChange` guard or submit validation. The navigation title falls back gracefully (`place.name.isEmpty ? "Place Detail" : place.name`) but the model itself holds an empty name, and `PlaceCardView` will then render an empty name. The capture flow enforces the 1–200 character rule in `AddPlaceConfirmView.performSave`, but the edit flow has no equivalent check.

**Fix:** Use a local `@State private var nameText: String` buffer and commit back to `place.name` on submit/dismiss with validation, matching the `sourceURLText` pattern already in the same view:

```swift
.onSubmit {
    let trimmed = nameText.trimmingCharacters(in: .whitespaces)
    if !trimmed.isEmpty { place.name = trimmed }
}
```

---

### WR-09: `computeStats` uses `propertiesToFetch` with keypaths to optional properties but fetches the full object anyway — misuse of the API may not achieve the intended optimization

**File:** `TripTracker/Features/Tracking/TrackingStats.swift:55`

**Issue:**

```swift
var placeDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
placeDescriptor.propertiesToFetch = [\SavedPlace.region, \SavedPlace.country]
if let visited = try? context.fetch(placeDescriptor) {
```

`propertiesToFetch` is a SwiftData hint that specifies which properties to prefetch. It does not exclude other properties from the returned object; it only controls which are prefetched eagerly vs. faulted lazily. The full `SavedPlace` model objects are returned regardless. This is not incorrect behavior, but the comment implies this avoids loading full objects, which is misleading. The actual result is the same as a normal fetch — all properties are accessible via faulting. The optimization value is minimal.

This is more a misleading comment than a bug, but if the intent was to fetch only `region` and `country` to avoid hydrating large fields like `notes`, the API does not work that way. In SwiftData, there is no equivalent of Core Data's `NSDictionaryResultType` for partial fetches.

**Fix:** Remove the `propertiesToFetch` line and update the comment to reflect that full objects are fetched and deduplication is done in-memory:

```swift
var placeDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
if let visited = try? context.fetch(placeDescriptor) {
    // Deduplicate regions and countries in-memory with Set
    stats.statesVisited = Set(visited.compactMap { $0.region }.filter { !$0.isEmpty }).count
    stats.countriesVisited = Set(visited.compactMap { $0.country }.filter { !$0.isEmpty }).count
}
```

---

## Info

### IN-01: `RootView` preview missing `FilterState` environment injection — will crash at runtime in preview

**File:** `TripTracker/App/RootView.swift:51-54`

**Issue:**

```swift
#Preview {
    RootView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
}
```

`RootView` reads `@Environment(FilterState.self)`, `@Environment(ThemeManager.self)`, and `@Environment(SyncStatusManager.self)`. The preview injects `ThemeManager` and `SyncStatusManager` but not `FilterState`. Running this preview will crash with "No FilterState in environment." The production app wires `filterState` correctly at the root in `TripTrackerApp`, but the preview is broken.

**Fix:**

```swift
#Preview {
    RootView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
        .environment(FilterState())
}
```

---

### IN-02: Magic number `216` in `SavedPlacesMapView` FAB padding comment is inaccurate with the dynamic bottom sheet height

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:150`

**Issue:**

```swift
.padding(.bottom, 216) // 200pt peek height + 16pt gap
```

The `BottomSheetView` computes peek height as `screenHeight * peekFraction` (0.25). On a 393pt iPhone 15 Pro display body height this is ~98pt, not 200pt. The hardcoded 216 does not adapt to screen size and will misplace the FAB on shorter or taller devices.

**Fix:** Expose the peek height computation from `BottomSheetView` via a `GeometryReader` in the parent, or use a preference key / `.coordinateSpace` approach to position the FAB relative to the actual sheet top edge.

---

### IN-03: `SchemaV1Tests` uses `SchemaV1.models` in `makeContainer()` but `SavedPlace` is now a `typealias` for `SchemaV2.SavedPlace` — round-trip tests may silently test the wrong schema

**File:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift:17-20`

**Issue:**

```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV1.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

`SchemaV1.models` contains `SchemaV1.SavedPlace.self`. The global `typealias SavedPlace = SchemaV2.SavedPlace` means that `FetchDescriptor<SavedPlace>()` in the test refers to `SchemaV2.SavedPlace`, but the container was created with only `SchemaV1.SavedPlace` registered. SwiftData may throw or silently return zero results when fetching a model type that is not registered in the container's schema. These tests may pass incidentally in the current build if SwiftData resolves the type by its stored-type name, but this is fragile.

**Fix:** Update `SchemaV1Tests.makeContainer()` to use `SchemaV2.models` (the current live schema), or explicitly qualify `FetchDescriptor<SchemaV1.SavedPlace>()`. Since `SchemaV1` is a frozen historical record, the tests should either be updated to use `SchemaV2` or removed in favor of the `SchemaV2Tests` suite.

---

### IN-04: `SavedPlacesMapView` uses `allPlaces.count` for the `placeCountLabel` but the list below shows only viewport-filtered results — the count label is misleading

**File:** `TripTracker/Features/Map/SavedPlacesMapView.swift:63-65`

**Issue:**

```swift
private var placeCountLabel: String {
    "\(allPlaces.count) place\(allPlaces.count == 1 ? "" : "s")"
}
```

`allPlaces` is an unfiltered `@Query` of all saved places. The bottom sheet list shows only viewport-filtered and filter-state-filtered places. The label says "47 places" when the list below it shows only 3 places in the current viewport. This is a UX inconsistency — users will wonder why 47 are listed as the count but only 3 rows appear.

**Fix:** Compute and display the count of actually displayed places. `MapPlaceListContent` could expose a count via a preference key or by restructuring so the filtered count is available to the parent.

---

_Reviewed: 2026-05-28_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
