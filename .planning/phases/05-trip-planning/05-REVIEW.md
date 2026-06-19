---
phase: 05-trip-planning
reviewed: 2026-06-18T00:00:00Z
depth: standard
files_reviewed: 24
files_reviewed_list:
  - TripTracker/App/TripTrackerApp.swift
  - TripTracker/Core/ClusterEngine.swift
  - TripTracker/Core/FeasibilityEngine.swift
  - TripTracker/Features/Planner/Components/DaySection.swift
  - TripTracker/Features/Planner/Components/DriveTimePill.swift
  - TripTracker/Features/Planner/Components/ExportTripSheet.swift
  - TripTracker/Features/Planner/Components/FeasibilityBannerView.swift
  - TripTracker/Features/Planner/Components/ItineraryStopRow.swift
  - TripTracker/Features/Planner/Components/RouteMapView.swift
  - TripTracker/Features/Planner/Components/TripCardView.swift
  - TripTracker/Features/Planner/DayTripSetupView.swift
  - TripTracker/Features/Planner/ItineraryDraftView.swift
  - TripTracker/Features/Planner/MultiDaySetupView.swift
  - TripTracker/Features/Planner/PlannerModels.swift
  - TripTracker/Features/Planner/PlannerView.swift
  - TripTracker/Features/Planner/TripDetailView.swift
  - TripTracker/Models/SavedPlace+Coordinate.swift
  - TripTracker/Models/SchemaV3.swift
  - TripTracker/Models/SchemaV4.swift
  - TripTracker/Services/DefaultPlannerEngine.swift
  - TripTracker/Services/MapExportService.swift
  - TripTracker/Services/PlannerEngine.swift
  - TripTracker/Services/RoutingService.swift
  - TripTracker/Services/TripPlanActor.swift
findings:
  critical: 2
  warning: 9
  info: 6
  total: 17
status: issues_found
---

# Phase 5: Code Review Report

**Reviewed:** 2026-06-18
**Depth:** standard
**Files Reviewed:** 24
**Status:** issues_found

## Summary

Phase 5 builds the trip-planning slice: SchemaV4 SwiftData models, pure
clustering/feasibility engines, MapKit route export, and the full SwiftUI planner
stack. The pure-function engines (FeasibilityEngine, ClusterEngine, MapExportService)
and the `@ModelActor` save path are mostly solid, with good nil-coordinate guarding and
clean URLComponents-based URL construction.

However, adversarial tracing surfaced two correctness defects that ship broken user
features, plus several robustness and concurrency problems:

1. **Multi-day manual editing is dead code** — `DaySection` accepts `onMove`/`onDelete`
   closures but never wires them to any `.onMove`/`.onDelete`/swipe modifier, so the
   advertised multi-day drag-reorder and swipe-remove do nothing. The Plan 05-03 SUMMARY
   claims this works.
2. **`moveStop(for:)` corrupts cross-day ordering** — it rebuilds `draft.stops` as
   `otherStops + dayStops`, which reorders day groups and then reassigns global sortIndexes
   by array position, scrambling other days' positions.

The dominant cross-cutting smell is `dayNumber` semantics: single-day trips and multi-day
"day 1" both use `dayNumber == 1`, while `isMultiDay` keys off `dayNumber > 1`. A multi-day
trip that clusters into a single populated day renders (and persists) as a single-day trip.

## Critical Issues

### CR-01: Multi-day reorder/delete closures are never connected — feature is dead

**File:** `TripTracker/Features/Planner/Components/DaySection.swift:24-27, 46-68`
**Issue:** `DaySection` declares `onMove: (IndexSet, Int) -> Void` and
`onDelete: (IndexSet) -> Void`, and `ItineraryDraftView.multiDayBody` (lines 471-485)
passes real implementations (`viewModel.moveStop`, `viewModel.deleteStop`). But the body of
`DaySection` renders the stops with a bare `ForEach(Array(stops.enumerated()) ...)` inside a
`VStack` — there is no `List`, no `.onMove`, no `.onDelete`, and no `.swipeActions`. The two
closures are stored and never invoked. The result: in multi-day trips the user cannot
reorder or remove any stop. EditButton toggles `isEditing` and `ItineraryStopRow` shows a
drag handle glyph, but dragging and swiping do nothing. Plan 05-03 SUMMARY asserts "full
manual editing (drag-reorder, add, remove ...) wired into ItineraryDraftView" — this claim
is false for the multi-day path.
**Fix:** Render the day's stops inside a mechanism that supports the gestures and call the
closures, e.g.:
```swift
// inside DaySection, replace the ForEach block with a List-backed section
List {
    ForEach(stops) { stop in
        ItineraryStopRow(stop: stop, stopNumber: ..., isEditing: isEditing)
    }
    .onMove(perform: onMove)
    .onDelete(perform: onDelete)
}
.frame(height: CGFloat(stops.count) * 72)
```
(Plus drive-time pills handled as separate rows.) Alternatively keep the VStack and add
`.swipeActions` to each row plus an explicit reorder affordance that calls `onMove`. Add a
UI test that asserts a multi-day stop can actually be removed and reordered.

### CR-02: `moveStop(for:)` scrambles other days and global ordering

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:82-91`
**Issue:** After reordering one day's stops, the method rebuilds the entire array as
`draft.stops = otherStops + dayStops`. This (a) physically moves the edited day's stops to
the end of `draft.stops`, behind every other day, and (b) `updateSortIndexes()` then assigns
`sortIndex = arrayIndex` over that reordered array (lines 128-132). Because `stops(for:)`
sorts by `sortIndex`, the edited day's stops now receive the highest sortIndexes globally.
For a 3-day trip, reordering Day 1 silently renumbers Day 2 and Day 3 stops and pushes Day 1
to the bottom of the persisted ordering. On save, `TripPlanActor.savePlan` writes
`sortIndex = index` per the corrupted array order, so the corruption persists. (This bug is
currently masked from the user only because CR-01 prevents the reorder gesture from firing —
fixing CR-01 exposes it.)
**Fix:** Reassign sortIndex *per day* and preserve day grouping. For example, rebuild only
the affected day's contiguous slice, or compute sortIndex within day boundaries:
```swift
func moveStop(for dayNumber: Int, from source: IndexSet, to destination: Int) {
    var dayStops = stops(for: dayNumber)
    dayStops.move(fromOffsets: source, toOffset: destination)
    // Write the new order back in place without disturbing other days.
    var reorderedIDs = dayStops.map(\.id)
    var cursor = 0
    for i in draft.stops.indices where draft.stops[i].dayNumber == dayNumber {
        if let id = reorderedIDs[safe: cursor] { /* place stop with this id at slot */ }
        cursor += 1
    }
    // then recompute sortIndex grouped by (dayNumber ascending, intra-day order)
    draft.isModified = true
    recomputeSortIndexesGroupedByDay()
}
```
The key invariant: `sortIndex` ordering must keep all of day N's stops contiguous and ahead
of day N+1's. `updateSortIndexes()` (flat array-position assignment) violates this whenever
the array is not already day-grouped.

## Warnings

### WR-01: Single-day `.onMove` indexes are offset by interleaved drive-time pills

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:399-446`
**Issue:** `singleDayBody` is a `List` whose `ForEach` emits *two* rows per stop for index>0
(a drive-time pill HStack and the `ItineraryStopRow`), but `.onMove`/`.onDelete` are attached
to that same `ForEach`. SwiftUI's `onMove`/`onDelete` offsets are element offsets of the
`ForEach` data (one per `stop`), not per rendered row, so the data-offset mapping is actually
correct here — but the visual layout interleaves a non-draggable pill above each row, which
makes drag targets ambiguous and can drop a stop into a slot whose visual pill belongs to a
different leg. After any move, the pills show stale drive times until `refineDriveTimes()`
completes, and the haversine re-estimate for the new predecessor is never recomputed (only
MKDirections refinement runs, and only for legs with both coordinates). A reordered stop can
therefore display a drive time for a leg that no longer exists until/unless refinement
succeeds.
**Fix:** Recompute haversine estimates for affected legs immediately inside `onMove`/`onDelete`
(before kicking off async refinement), so the pill is never showing a stale leg. Consider
moving the pill out of the draggable `ForEach` (e.g., render it inside the row) so drag
geometry is unambiguous.

### WR-02: `markComplete` uses `model(for:)` — the exact API the team deemed unreliable

**File:** `TripTracker/Services/TripPlanActor.swift:42`
**Issue:** `guard let plan = modelContext.model(for: planID) as? TripPlan else { return }`.
Plan 05-02's own decisions (SUMMARY 05-02, decision 2 and "Auto-fixed Issues" #1) explicitly
abandoned `model(for:)` in favor of `fetch(FetchDescriptor)` because `model(for:)` is
"unreliable with in-memory stores in parallel clone environments" and returns stale results.
`markComplete` reintroduces `model(for:)` for the `TripPlan` lookup. If it returns nil (or a
stale object), the method silently `return`s — the trip is never marked complete, no error is
surfaced, and `TripDetailView.markTripComplete` shows the success badge anyway (it only
catches thrown errors, and `markComplete` throws nothing on the nil path). The user sees
"Trip complete" while nothing was persisted.
**Fix:** Resolve the plan via fetch + filter on `persistentModelID` (mirroring `generateDayTrip`),
or at minimum throw a dedicated error on the nil path so the UI can report failure rather than
showing a false success:
```swift
guard let plan = modelContext.model(for: planID) as? TripPlan else {
    throw PlannerError.insufficientPlaces // or a new .planNotFound
}
```

### WR-03: `TripDetailView` shows success badge even when nothing was marked complete

**File:** `TripTracker/Features/Planner/TripDetailView.swift:309-326`
**Issue:** `markTripComplete()` sets `showSuccessBadge = true` whenever `markComplete` does
not *throw*. Combined with WR-02 (the nil-plan path returns without throwing) and the fact
that `markComplete` swallows the SavedPlace fetch error (`(try? ... ) ?? []`), the badge and
the "N places visited" copy can claim success when zero places were updated. The view also
never refreshes `trip.isCompleted`/place statuses from the actor's separate context, so the
"Mark Trip Complete" button and per-stop checkmarks may not update until a SwiftData history
merge propagates.
**Fix:** Have `markComplete` return the count of places actually marked (and throw on
plan-not-found). Show the badge only when count > 0; otherwise show an error. Confirm the
cross-context save propagates to the `@Query`-backed `allPlaces`/`trips` (SwiftData history or
re-fetch) before claiming success.

### WR-04: Apple Maps export builds map items with no name/address — route may be unusable

**File:** `TripTracker/Services/MapExportService.swift:25-42`
**Issue:** `appleMapItems(from:)` creates `MKMapItem(location:address:)` with `address: nil`
for every stop, then `openAppleMaps` calls `MKMapItem.openMaps(with:launchOptions:)`. Apple
Maps directions launched from coordinate-only map items with no placemark/name frequently
fail to render a usable multi-stop route (and `MKMapItem.openMaps` historically honors at most
the first source + destination for directions, ignoring intermediate items). The export is the
paid-tier value proposition ("paid to optimize ... export"), so a silently degraded Apple Maps
hand-off is a meaningful defect. No fallback or user feedback exists if the hand-off opens an
empty/again-search Maps screen.
**Fix:** Populate a name/address on each `MKMapItem` (reverse-geocode or pass the stop name
through), and verify multi-stop directions actually render on device. If `MKMapItem.openMaps`
cannot carry intermediate waypoints, document the limitation and fall back to the same
source+destination strategy used for Google Maps over the waypoint cap.

### WR-05: Google Maps over-cap export silently drops all intermediate stops

**File:** `TripTracker/Features/Planner/Components/ExportTripSheet.swift:61-68`
**Issue:** For trips with more than 5 stops, `openGoogleMaps` builds a URL with only
`[stops.first!, stops.last!]` — every intermediate stop is discarded with no user indication.
A user exporting a 9-stop itinerary gets directions from stop 1 straight to stop 9. While the
URL-length cap (Pitfall 8) is a legitimate concern, silently dropping the user's planned route
is a correctness/expectation failure for a headline feature. The force-unwraps `stops.first!`
/`stops.last!` are guarded by `canExport` (`count >= 2`) in the dialog, so they are safe, but
the silent data loss is not.
**Fix:** Either chunk the route across the Google Maps waypoint limit (Google supports up to
~10 waypoints in the dir API), or surface a message ("Only start and end exported — too many
stops for Google Maps") so the user understands the degraded route. Document the threshold in
user-facing copy.

### WR-06: `seedCentroids` farthest-point fill is O(n²) per pick but, worse, can return fewer than k centroids, silently shrinking the trip

**File:** `TripTracker/Core/ClusterEngine.swift:100-126`
**Issue:** The `while seeds.count < k` loop `break`s when the farthest candidate is already a
seed (duplicate coordinate) — comment says "fewer distinct coords than k." This is a real
correctness path: if there are >= k valid places but they occupy < k *distinct* coordinates
(e.g., several saves at the same lat/lon, common with manual saves snapped to a city center),
clustering proceeds with fewer than `effectiveK` centroids. `assignToCentroids` then produces
fewer clusters, and `clusterPlaces` pads with empty days. The requested N-day trip silently
collapses to fewer populated days with no warning. Equality is also exact-Double comparison
(`$0.latitude == f.latitude`), which is fragile.
**Fix:** When distinct coordinates < k, still produce k seeds by jittering or by allowing
duplicate centroids that Lloyd iteration will separate, OR surface that the region only
supports M days. Replace exact Double equality with a small epsilon or de-duplicate up front.

### WR-07: `dayNumber` semantics collide between single-day and multi-day "day 1"

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:44-46`;
`TripTracker/Features/Planner/TripDetailView.swift:59-61`;
`TripTracker/Features/Planner/MultiDaySetupView.swift:330-331`
**Issue:** Day-trip stops are created with `dayNumber = 1` (DayTripSetupView:249) and the
single-day path is identified by `isMultiDay == false`, where `isMultiDay` is
`stops.contains { $0.dayNumber > 1 }`. Multi-day generation assigns `dayNum = dayIndex + 1`,
so the first day of a multi-day trip is also `dayNumber == 1`. Consequence: a multi-day trip
whose clustering yields only one non-empty day (all `dayNumber == 1`) is rendered and saved as
a *single-day* trip — the day labels and per-day grouping are lost. `addStop` also computes
`targetDay = dayNumbers.last ?? 1` and appends to that day, which for a single-day trip with
`dayNumber == 1` is fine, but the overloaded meaning makes the code fragile.
**Fix:** Use a dedicated marker for day-trips (e.g., `dayNumber == 0` as the doc comment in
PlannerModels:37 actually states: "0 = day trip; 1+ = multi-day") and make day-trip generation
emit `dayNumber = 0`. Then `isMultiDay` is unambiguous. Currently DayTripSetupView contradicts
its own model documentation by emitting `dayNumber = 1`.

### WR-08: `searchLocation` in MultiDaySetupView mutates view state off the main actor without `MainActor.run`

**File:** `TripTracker/Features/Planner/MultiDaySetupView.swift:261-266`
**Issue:** The `Task` started in `searchLocation` writes `viewModel.searchResults` and
`viewModel.isSearching` directly after `await search.start()`. `MultiDaySetupViewModel` is
`@MainActor`, and the enclosing `searchLocation` is a `View` method (MainActor), so the Task
inherits MainActor isolation — this happens to be safe. But the sibling `DayTripSetupView.searchLocation`
(lines 178-184) wraps the same writes in an explicit `await MainActor.run { ... }`. The two
files use inconsistent patterns for identical work; the implicit-isolation version is easy to
break (e.g., if someone marks the closure `@Sendable` or detaches it). Also, neither version
cancels the prior in-flight search when the query changes rapidly, so out-of-order responses
can overwrite newer results with stale ones (last-writer-wins race on `searchResults`).
**Fix:** Standardize on one pattern. Store the search `Task` and cancel it on each new
keystroke before starting a new one, so a stale slow response cannot clobber fresh results.

### WR-09: `recalculateFeasibility` sums drive time across *all days* of a multi-day trip

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:154-162`;
`TripTracker/Features/Planner/MultiDaySetupView.swift:364-370`;
`TripTracker/Features/Planner/DayTripSetupView.swift:256-262`
**Issue:** `checkExcessiveDriving` is documented as a *per-day* threshold (D-03, 6h/day), but
`recalculateFeasibility` and both setup views feed it `draft.stops.reduce(0) { $0 + $1.driveTimeSeconds }`
— the total across every stop in the entire itinerary. For a 7-day trip this sums 7 days of
driving and will fire "excessive driving — long day" almost always, even when each individual
day is well under 6h. `checkBacktracking` is similarly run over the flattened cross-day
coordinate list, so the last stop of day 1 to the first stop of day 2 is treated as an
intra-route leg and can produce spurious backtracking warnings.
**Fix:** Compute feasibility per `dayNumber` group: sum drive time within each day and call
`checkExcessiveDriving` once per day; run `checkBacktracking` on each day's coordinate list
separately. The `FeasibilityWarning` could carry the day number for display.

## Info

### IN-01: `RoutingConstants.avgSpeedMPS` uses 3600 in one place, `3_600` elsewhere — and the value contradicts the SUMMARY

**File:** `TripTracker/Services/RoutingService.swift:39`
**Issue:** Code computes `55_000 / 3600`. The 05-01 SUMMARY (line 17) documents
`RoutingConstants.avgSpeedMPS = 55_000/3_600`. Same value, but the literal style is
inconsistent with the rest of the file's underscore grouping. Minor, but worth aligning for
grep-ability. No correctness impact.
**Fix:** Use `55_000 / 3_600` for consistency, and add a brief note that the haversine
estimate intentionally undershoots highway speeds.

### IN-02: Empty `onChange` closure on EditButton is dead

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:338-341`
**Issue:** `EditButton().onChange(of: viewModel.isEditMode) { _, _ in }` — the closure body is
empty and does nothing. It reads as leftover scaffolding.
**Fix:** Remove the `.onChange` modifier entirely; the `environment(\.editMode, ...)` binding
below already drives `isEditMode`.

### IN-03: `orderStops` free function in ClusterEngine duplicates `clusterOrderStops`

**File:** `TripTracker/Core/ClusterEngine.swift:164-166`
**Issue:** `func orderStops(_:from:)` is a one-line pass-through to `clusterOrderStops`. It
appears to exist only for test naming. There is also a same-named `orderStops` in
DefaultPlannerEngine.swift (line 190) with a different signature operating on
`(id, coordinate)` pairs. Two file-level free functions named `orderStops` with different
signatures in the same module is confusing.
**Fix:** Either remove the ClusterEngine `orderStops` wrapper (call `clusterOrderStops`
directly in tests) or rename one of the two to disambiguate (`orderStopsInCluster`).

### IN-04: `fullBleed` parameter is passed `false` at every call site

**File:** `TripTracker/Features/Planner/Components/RouteMapView.swift:24, 48`;
callers `ItineraryDraftView.swift:220`, `TripDetailView.swift:77`
**Issue:** Both production call sites pass `fullBleed: false`, and the `.frame(height:)` is set
by the caller, so the `if(fullBleed)` branch and its custom `if` view extension are never
exercised. The header comment claims a "full-bleed detail map" usage that does not exist.
**Fix:** Remove the unused `fullBleed` parameter and the private `if` extension, or wire up the
intended full-bleed detail usage.

### IN-05: `isMarkingComplete` is set true then immediately overwritten by `defer`

**File:** `TripTracker/Features/Planner/TripDetailView.swift:310-313`
**Issue:** `markTripComplete` sets `isMarkingComplete = true` then registers
`defer { isMarkingComplete = false }`. Because the `await` body runs synchronously up to the
first suspension and the actor call is fast, the spinner may never visibly appear; the pattern
is fine but the `defer` placement before any `await` is slightly surprising. No bug, but the
spinner UX is effectively unreachable for fast saves.
**Fix:** No change required; optionally introduce a minimum-visible-duration if a spinner is
desired.

### IN-06: `addStop` first-stop drive time is set to 0 and never reconciled

**File:** `TripTracker/Features/Planner/ItineraryDraftView.swift:101-107`
**Issue:** When a stop is added to a day that currently has no stops (`prevCoord == nil`),
`driveSeconds = 0`. If that day later gains an earlier stop via reorder, the 0 estimate is not
recomputed (the pill is only shown for `index > 0`, so this is usually hidden), but the
persisted `estimatedDriveTimeSeconds = 0` can surface later. Low impact given the pill
visibility rule.
**Fix:** Recompute the first-stop estimate from the day's preceding context (or origin) when
day membership/order changes.

---

_Reviewed: 2026-06-18_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_
