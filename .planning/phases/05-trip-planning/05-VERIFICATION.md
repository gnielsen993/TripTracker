---
phase: 05-trip-planning
verified: 2026-06-18T00:00:00Z
status: gaps_found
score: 4/6 must-haves verified
overrides_applied: 0
gaps:
  - truth: "User can drag to reorder stops, add a saved place not in the draft, or remove a stop — the itinerary recalculates drive times after each edit (PLAN-04)"
    status: failed
    reason: >
      Multi-day manual editing (drag-reorder and swipe-remove) is dead code. DaySection
      accepts onMove and onDelete closures and ItineraryDraftView.multiDayBody passes real
      implementations, but DaySection renders stops in a plain VStack/ForEach with no
      List, no .onMove, no .onDelete, and no .swipeActions. The closures are stored but
      never invoked. EditButton toggles isEditing and the drag-handle glyph renders in
      ItineraryStopRow, but dragging and swiping do nothing in multi-day mode.
      Single-day path uses a List with .onMove and .onDelete and IS functional.
      The phase goal requires editing to work for all trips; multi-day is a stated use case.
    artifacts:
      - path: "TripTracker/Features/Planner/Components/DaySection.swift"
        issue: >
          Body uses ForEach inside a VStack (lines 47–67). No List, no .onMove,
          no .onDelete, no .swipeActions. The onMove and onDelete parameters
          (lines 25–27) are stored but never called by any view modifier.
      - path: "TripTracker/Features/Planner/ItineraryDraftView.swift"
        issue: >
          moveStop(for:from:to:) (lines 82–91) rebuilds draft.stops as
          otherStops + dayStops, placing the edited day's stops at the end of the
          array, then updateSortIndexes() (lines 128–132) assigns sortIndex by flat
          array position — scrambling cross-day ordering. Even if CR-01 were fixed,
          invoking the closure would corrupt other days' sortIndex values.
    missing:
      - "Replace the VStack/ForEach in DaySection with a List + ForEach that attaches .onMove(perform: onMove) and .onDelete(perform: onDelete), or add .swipeActions to each ItineraryStopRow calling onDelete at the correct day-local index"
      - "Rewrite moveStop(for:) to reorder only the target day's stops in-place and recompute sortIndex per-day (contiguous ranges), not by flat array position across all days"

  - truth: "The planner flags days with excessive driving, overpacked stops, or backtracking — warnings appear inline before commit (PLAN-03)"
    status: failed
    reason: >
      The FeasibilityEngine functions are correctly implemented and unit-tested as
      pure functions (checkExcessiveDriving, checkOverpackedStops, checkBacktracking).
      However, recalculateFeasibility() in ItineraryDraftView (line 156) feeds
      checkExcessiveDriving the sum of ALL stops across all days of the entire draft,
      not per-day totals. For a 7-day trip this sums 7 days of driving and will
      almost always fire "excessive driving — long day" even when each individual day
      is under 6h. checkBacktracking is similarly run over the flattened cross-day
      coordinate list, making the last stop of day N and the first stop of day N+1
      appear as an intra-route leg and generate spurious backtracking warnings.
      The same flat-sum pattern appears in DayTripSetupView and MultiDaySetupView.
      For single-day trips the calculation is correct because all stops are one day;
      for multi-day trips the feasibility warnings are systematically wrong.
      The Success Criterion requires "warns about days with excessive driving" — the
      per-day scope is the documented contract (D-03: 6h/day threshold).
    artifacts:
      - path: "TripTracker/Features/Planner/ItineraryDraftView.swift"
        issue: "Lines 154–162: recalculateFeasibility sums draft.stops.reduce(0) { $0 + $1.driveTimeSeconds } across all days before calling checkExcessiveDriving; checkBacktracking receives flattened cross-day coordinates"
      - path: "TripTracker/Features/Planner/MultiDaySetupView.swift"
        issue: "Lines 364–370: same flat-sum pattern for feasibility on initial multi-day generation"
    missing:
      - "Compute feasibility per dayNumber group: group stops by dayNumber, call checkExcessiveDriving and checkBacktracking once per day on that day's stops only"
      - "Optionally carry the day number in FeasibilityWarning.message for display clarity"
human_verification:
  - test: "Day-trip flow end-to-end on simulator"
    expected: "Planner tab → Plan a Trip → Day Trip → search location → set radius → Generate Day Trip shows 4–5 stop ordered itinerary with ~drive-time pills that refine to non-~ values; Save Trip persists and trip appears as card in Planner list"
    why_human: "MapKit MKDirections refinement, animation behavior, and the save → dismiss → list-update flow cannot be verified by grep"
  - test: "Multi-day draft rendering and label editing on simulator"
    expected: "Multi-Day setup → Build Multi-Day Trip → day sections appear with auto-labels like 'Day 2 — Moab area'; tapping a day label allows inline editing"
    why_human: "ClusterEngine geographic grouping quality and label rendering requires visual inspection on device/simulator with real saved places"
  - test: "Export to Apple Maps on simulator"
    expected: "Export Route → Open in Apple Maps opens Maps with all stops loaded as a multi-stop route"
    why_human: "MKMapItem.openMaps launch behavior and whether multi-stop Apple Maps directions actually render requires device/simulator execution"
  - test: "Export to Google Maps on simulator"
    expected: "Export Route → Open in Google Maps opens the Google Maps app or Safari with the route; trips with 6+ stops show only origin and destination with user-visible notice"
    why_human: "URL scheme launch, Google Maps app detection, and the over-cap silent-drop behavior require device testing"
  - test: "Mark Trip Complete updates visited status on simulator"
    expected: "Open saved trip → Mark Trip Complete → confirm → success badge appears; navigating to place detail shows the stops as visited on the map/list"
    why_human: "Cross-context SwiftData write propagation (TripPlanActor → @Query in PlannerView) and the success badge truthfulness (WR-02/WR-03) require runtime verification"
---

# Phase 5: Trip Planning Verification Report

**Phase Goal:** Users can generate day trips and multi-day itineraries from their saved places, receive honest feasibility feedback, edit stops manually, export routes to Apple Maps or Google Maps, and mark trips complete to update visited status.
**Verified:** 2026-06-18
**Status:** gaps_found
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | User can open the Planner, set a starting point and radius, and receive a ranked list of nearby saved places assembled into a same-day itinerary with estimated drive times between stops (PLAN-01) | VERIFIED | DayTripSetupView.swift implements MKLocalSearch start location + radius Stepper, calls DefaultPlannerEngine.generateDayTrip (nearest-neighbor, 4–5 stop cap), builds DraftItinerary with haversine DriveTimePill estimates, presents ItineraryDraftView |
| 2 | User can build a multi-day trip by selecting a region, number of days, and must-include pins; the planner groups remaining saved places into days by geography and returns a draft itinerary (PLAN-02) | VERIFIED | MultiDaySetupView.swift has Stepper (2–14 days), must-include multi-select, calls DefaultPlannerEngine.generateMultiDayTrip which delegates to ClusterEngine.clusterPlaces (seeded k-means-lite, 20-iteration cap, D-11 must-include anchoring, D-12 dayLabel auto-labels). Result presented as DaySection groups in ItineraryDraftView |
| 3 | The planner flags days with excessive driving, overpacked stops, or backtracking — warnings appear inline before commit (PLAN-03) | FAILED | FeasibilityEngine functions are implemented correctly as pure functions (all FeasibilityTests pass). However, recalculateFeasibility() in ItineraryDraftView (line 156) and MultiDaySetupView feed checkExcessiveDriving the SUM of drive seconds across ALL days and checkBacktracking the flattened cross-day coordinate list — violating the documented per-day threshold (D-03: 6h/day). Multi-day trips will produce false-positive "excessive driving" warnings and spurious backtracking alerts for cross-day legs |
| 4 | User can drag to reorder stops, add a saved place not in the draft, or remove a stop — the itinerary recalculates drive times after each edit (PLAN-04) | FAILED | Two distinct defects block this for multi-day trips (CR-01, CR-02). Single-day path: functional — List with .onMove and .onDelete in singleDayBody. Multi-day path: DaySection.body renders stops in a bare VStack/ForEach with no List, no .onMove, no .onDelete, no .swipeActions; the onMove/onDelete closures passed from ItineraryDraftView.multiDayBody are stored but never invoked. Additionally, moveStop(for:) would corrupt cross-day sortIndex even if called (rebuilds draft.stops as otherStops + dayStops and reassigns flat sortIndex). "Add Stop" affordance works for both paths via AddStopPickerView |
| 5 | User can export the trip to Apple Maps or Google Maps — export opens the selected map app with all stops loaded (PLAN-05) | VERIFIED | ExportTripSheet.swift presents .confirmationDialog with "Open in Apple Maps" and "Open in Google Maps". MapExportService builds URLs via URLComponents/URLQueryItem (no string concat). Adaptive D-09: ≤5 stops uses multi-waypoint URL; >5 stops falls back to origin+destination only. Export accessible from both ItineraryDraftView toolbar and TripDetailView. Note: Apple Maps export builds MKMapItem with address:nil (no place names), and MKMapItem.openMaps multi-stop behavior requires human verification |
| 6 | User can tap "Mark Trip Complete"; all saved places in the itinerary have visited status updated with the trip's end date (PLAN-06) | VERIFIED | TripPlanActor.markComplete (line 40) fetches the TripPlan, iterates orderedItems, fetches all SavedPlaces, filters to the trip's placeIDs, sets status = .visited and visitedAt = endDate, stamps plan completion fields, calls try modelContext.save(). TripDetailView.markTripComplete calls the actor and shows success badge. TripCompletionTests pass. Note: markComplete uses model(for:) for TripPlan lookup (line 42) which the team's own SUMMARY flagged as unreliable; the nil path silently returns without throwing, so the UI may show success when nothing persisted — requires human verification |

**Score:** 4/6 truths verified

### Deferred Items

None identified — no later milestone phases address the failed truths.

### Required Artifacts

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `TripTracker/Models/SchemaV4.swift` | SchemaV4 VersionedSchema with TripPlan + ItineraryItem + 4 frozen models | VERIFIED | Defines enum SchemaV4: VersionedSchema, versionIdentifier = 4.0.0, models contains 6 types; TripPlan and ItineraryItem present with correct fields including orderedItems computed property |
| `TripTracker/Services/RoutingService.swift` | RoutingService protocol + DefaultRoutingService + haversine + RoutingConstants | VERIFIED | protocol RoutingService: Sendable; DefaultRoutingService with haversineMeters free function; RoutingConstants.avgSpeedMPS; coordinate clamping; MKMapItem(location:address:) not deprecated MKPlacemark |
| `TripTracker/Core/FeasibilityEngine.swift` | FeasibilityWarning + three check functions | VERIFIED | struct FeasibilityWarning: Equatable with three-case Kind; checkExcessiveDriving, checkOverpackedStops, checkBacktracking all implemented; no SwiftData import |
| `TripTracker/Services/MapExportService.swift` | Static URL construction via URLComponents | VERIFIED | appleMapItems, googleMapsURL (URLComponents/URLQueryItem, pipe-joined waypoints), openAppleMaps present; returns nil for <2 stops |
| `TripTracker/Core/ClusterEngine.swift` | Pure clustering functions | VERIFIED | clusterPlaces, seedCentroids, dayLabel, orderStops, clusterOrderStops all present; 20-iteration Lloyd cap; nil-coordinate guards; @testable accessible |
| `TripTracker/Services/DefaultPlannerEngine.swift` | generateDayTrip + generateMultiDayTrip GREEN | VERIFIED | Both methods implemented; generateDayTrip uses fetch-based ID resolution, nearest-neighbor ordering, 5-stop cap; generateMultiDayTrip delegates to clusterPlaces |
| `TripTracker/Services/TripPlanActor.swift` | @ModelActor savePlan + markComplete | VERIFIED | savePlan inserts TripPlan, then ItineraryItems post-insert with ascending sortIndex, explicit try modelContext.save(); markComplete stamps visited status and plan completion fields |
| `TripTracker/Features/Planner/Components/DaySection.swift` | Per-day container with draggable stop list | FAILED | DaySection exists and renders day header + stop list correctly, but the stop list is a VStack/ForEach with no drag/delete gesture mechanism; onMove and onDelete parameters are declared (lines 25–27) but never wired to any SwiftUI modifier |
| `TripTracker/Features/Planner/ItineraryDraftView.swift` | Draft view with full editing + feasibility | PARTIAL | singleDayBody has functional .onMove/.onDelete on a List; multiDayBody passes closures to DaySection but they are never invoked; feasibility calculation is flat (cross-day) not per-day |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| TripTrackerApp.swift | SchemaV4.models | Schema(SchemaV4.models) | VERIFIED | Line 18 confirmed |
| ItineraryDraftView.swift | TripPlanActor.savePlan | Save Trip button tap | VERIFIED | Lines 278–281 call actor.savePlan(draft) |
| PlannerEngine.swift | RoutingService.estimatedDriveTime | haversine ordering in DefaultPlannerEngine | VERIFIED | orderStops uses haversineMeters; DraftStop construction uses routing.estimatedDriveTime |
| ItineraryDraftView.swift | FeasibilityEngine checks | FeasibilityBannerView from FeasibilityWarning list | VERIFIED (wired) / PARTIAL (logic) | recalculateFeasibility() calls all three check functions and populates draft.feasibilityWarnings; FeasibilityBannerView renders them — but the per-day scope is wrong for multi-day |
| ExportTripSheet.swift | MapExportService | googleMapsURL / openAppleMaps | VERIFIED | Lines 63, 67, 38 call MapExportService static methods |
| TripPlanActor.swift | SavedPlace.status (.visited) | markComplete updates status via savedPlaceID lookup | VERIFIED | Lines 53–56 set status = .visited and visitedAt = endDate per place |
| PlannerView.swift | TripDetailView | NavigationLink in trip list | VERIFIED | Line 105: NavigationLink(destination: TripDetailView(trip: trip)) |
| ItineraryDraftView.multiDayBody | DaySection.onMove | moveStop(for:) closure | NOT_WIRED | Closure passed at lines 476–480 but DaySection never calls it — no .onMove modifier in DaySection.body |
| ItineraryDraftView.multiDayBody | DaySection.onDelete | deleteStop(for:) closure | NOT_WIRED | Closure passed at lines 481–484 but DaySection never calls it — no .onDelete or .swipeActions in DaySection.body |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| PlannerView.swift | trips: [TripPlan] | @Query(sort: \TripPlan.createdAt, order: .reverse) | Yes — live SwiftData query | FLOWING |
| ItineraryDraftView.swift | draft.stops | DraftItinerary passed from setup view via generateDayTrip/generateMultiDayTrip | Yes — resolved from ModelContext fetch | FLOWING |
| TripDetailView.swift | orderedItems | trip.orderedItems (from TripPlan @Model) | Yes — SwiftData sorted relationship | FLOWING |
| TripDetailView.swift | allPlaces | @Query(sort: \SavedPlace.name) | Yes — live SwiftData query | FLOWING |

### Behavioral Spot-Checks

Skipped — the app requires a running iOS simulator with a populated SwiftData store. No runnable standalone entry points for the Planner feature can be invoked by grep or swift command. Human verification items above cover the critical runtime behaviors.

### Probe Execution

No probe scripts found for this phase. `find scripts -name "probe-*.sh"` returned no results.

### Requirements Coverage

| Requirement | Source Plan | Description | Status | Evidence |
|-------------|------------|-------------|--------|----------|
| PLAN-01 | 05-02, 05-01 | Generate day trip from saved places near starting point | SATISFIED | DayTripSetupView → DefaultPlannerEngine.generateDayTrip → ItineraryDraftView with drive-time pills |
| PLAN-02 | 05-03, 05-01 | Build multi-day trip from region, day count, must-include pins | SATISFIED | MultiDaySetupView → DefaultPlannerEngine.generateMultiDayTrip → ClusterEngine.clusterPlaces |
| PLAN-03 | 05-02, 05-03 | App flags feasibility issues: too much driving, overpacked, backtracking | BLOCKED | FeasibilityEngine pure functions correct but feasibility is computed across all days (flat), not per-day. Multi-day trips receive wrong warnings |
| PLAN-04 | 05-03 | User can manually add, remove, or reorder stops | BLOCKED | Add-stop works; single-day reorder/remove works. Multi-day reorder and remove are dead code (DaySection has no .onMove/.onDelete wiring) |
| PLAN-05 | 05-04, 05-01 | Export trip as route to Apple Maps or Google Maps | SATISFIED | ExportTripSheet → MapExportService; adaptive D-09 format; accessible from draft and detail |
| PLAN-06 | 05-04, 05-01 | Mark trip complete; visited places update their visited status | SATISFIED | TripPlanActor.markComplete sets visited status + stamps dates + explicit save |

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| DaySection.swift | 25–27, 47–68 | onMove/onDelete closures stored but no SwiftUI gesture modifier wires them | BLOCKER | Multi-day reorder and delete silently do nothing; the feature is dead |
| ItineraryDraftView.swift | 82–91 | moveStop(for:) rebuilds draft.stops as otherStops + dayStops then assigns flat sortIndex, corrupting cross-day ordering | BLOCKER | Would corrupt persisted sortIndex for all days whenever a multi-day stop is reordered |
| ItineraryDraftView.swift | 154–162 | recalculateFeasibility sums drive time across all days for checkExcessiveDriving and passes flat coordinate list to checkBacktracking | WARNING | False-positive "excessive driving" warnings on multi-day trips; spurious backtracking warnings for cross-day legs |
| PlannerView.swift | 7 (comment) | "Multi-Day routes to a placeholder until Plan 05-03" comment — stale, multi-day is now wired | INFO | Dead comment; Plan 05-03 delivered MultiDaySetupView |
| TripPlanActor.swift | 42 | model(for:) used to fetch TripPlan in markComplete despite the team's own decision (SUMMARY 05-02) to abandon it for fetch() due to in-memory store unreliability | WARNING | Nil plan lookup silently returns without throwing; UI shows success badge even if nothing was persisted |

No `TBD`, `FIXME`, or `XXX` debt markers found in any phase 05 modified file.

### Human Verification Required

### 1. Day-Trip End-to-End Flow

**Test:** On simulator — Planner tab → "Plan a Trip" → "Day Trip" → search for a location → set radius → "Generate Day Trip"
**Expected:** 4–5 stop ordered itinerary appears with ~N min drive-time pills; pills refine to non-~ values after a few seconds; a long-drive itinerary shows a feasibility banner; "Save Trip" persists and the trip card appears in the Planner list
**Why human:** MKDirections async refinement, animation, and save → dismiss → list update flow require a running simulator

### 2. Multi-Day Draft Day Sections and Label Editing

**Test:** On simulator — Multi-Day setup with 3+ days of saved places → "Build Multi-Day Trip"
**Expected:** Day sections appear with auto-labels derived from locality (e.g., "Day 2 — Moab area"); tapping a day label activates an inline TextField; saving the edited label persists in the draft
**Why human:** ClusterEngine geographic grouping quality and label rendering require real saved-place data on simulator

### 3. Export to Apple Maps

**Test:** On simulator with a saved trip — TripDetailView → "Export Route" → "Open in Apple Maps"
**Expected:** Apple Maps app opens with the trip's stops displayed as a multi-stop driving route
**Why human:** MKMapItem.openMaps multi-stop behavior (MapKit currently builds items with address:nil — no place names), and whether Apple Maps actually renders intermediate waypoints, require device/simulator execution

### 4. Export to Google Maps (over-cap behavior)

**Test:** On simulator — export a trip with 6+ stops → "Open in Google Maps"
**Expected:** Google Maps opens, but the route only shows start and end stops; no user-facing notice of the dropped intermediate stops currently exists (WR-05)
**Why human:** URL scheme launch and over-cap behavior require device testing; silent data loss is a UX concern

### 5. Mark Trip Complete — Persistence and Badge Accuracy

**Test:** On simulator — open a saved trip → "Mark Trip Complete" → confirm
**Expected:** Success badge "Trip complete — N places visited" appears AND the stops' places actually show as visited on the main map/tracking view
**Why human:** Cross-context SwiftData write propagation from TripPlanActor (separate ModelContext) to the @Query-backed PlannerView/MapView requires runtime observation; WR-02 means the model(for:) lookup may silently fail with the success badge showing regardless

---

## Gaps Summary

Two blockers prevent the phase goal from being fully achieved:

**BLOCKER 1 — PLAN-04 multi-day editing is dead code (CR-01 confirmed):**
`DaySection.body` renders stops in a `VStack(ForEach(...))`. The `onMove: (IndexSet, Int) -> Void` and `onDelete: (IndexSet) -> Void` parameters are present on the struct but no SwiftUI modifier (`.onMove`, `.onDelete`, `.swipeActions`) in the body calls them. `ItineraryDraftView.multiDayBody` passes real `viewModel.moveStop` and `viewModel.deleteStop` closures at lines 476–484, but they can never fire. The drag-handle glyph from `ItineraryStopRow` is visible in edit mode but dragging does nothing.

**BLOCKER 2 — moveStop would corrupt cross-day ordering if called (CR-02 confirmed):**
`moveStop(for:dayNumber:from:to:)` at lines 82–91 rebuilds `draft.stops` as `otherStops + dayStops` (placing the edited day's stops at the end of the flat array behind all other days) and then assigns `sortIndex = arrayIndex` over the reordered flat array. After this, `TripPlanActor.savePlan` would write the corrupted sortIndexes to SwiftData. This bug is currently masked by CR-01 (the reorder gesture cannot fire), but fixing CR-01 exposes it immediately.

**BLOCKER 3 — PLAN-03 feasibility scope is per-day but implementation is cross-day:**
`checkExcessiveDriving` is documented as a per-day threshold (D-03: 6h/day). `recalculateFeasibility()` passes the total drive time across all days' stops, and `checkBacktracking` receives the flattened cross-day coordinate list. A 3-day trip averaging 2h driving/day would sum to 6h total and always fire the "excessive driving" warning. `checkBacktracking` would flag the overnight gap between day 1's last stop and day 2's first stop as backtracking.

**Non-blocking gaps (documented in REVIEW.md):**
- WR-02: `markComplete` uses `model(for:)` which was explicitly abandoned in favor of `fetch()` — nil path silently returns, potentially showing false success badge
- WR-03: Success badge shown regardless of whether markComplete actually persisted anything
- WR-04: Apple Maps export builds items with `address: nil` — multi-stop route may not render
- WR-05: Over-cap Google Maps export silently drops all intermediate stops with no user notice

---

_Verified: 2026-06-18_
_Verifier: Claude (gsd-verifier)_
