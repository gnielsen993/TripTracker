# Phase 5: Trip Planning — Research

**Researched:** 2026-06-18
**Domain:** Trip generation, MKDirections, geographic clustering, SchemaV4 migration, map-app URL export
**Confidence:** HIGH

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

**Day-Trip Assembly (PLAN-01)**
- D-01: Auto-fill, then trim. Given a start point + radius, the planner auto-selects the best nearby saved places, builds an ordered route, and the user removes unwanted stops.
- D-02: Default cap ~4–5 stops per generated day trip. The auto-fill respects this cap; the user can manually add more (which then surfaces feasibility warnings rather than being blocked).

**Feasibility Rules (PLAN-03)**
- D-03: Default "too much driving" threshold is ~6 hours/day, user-configurable (Settings).
- D-04: Warnings are **warn-only, never blocking.** Inline warnings for excessive driving, overpacked days, and backtracking.
- D-05: Include a **simple backtracking heuristic** this phase (flag a stop that adds a significant detour versus the route's overall direction).

**Drive-Time Engine (PLAN-01 / PLAN-04)**
- D-06: **Hybrid** drive times. Instant haversine/avg-speed estimate for generation and live edits; `MKDirections` refinement when a trip is opened/committed. Routing sits behind a **mockable service wrapper** (no live `MKDirections` calls in unit tests).
- D-07: When `MKDirections` is unavailable (offline, throttled, or a leg fails), fall back to the haversine estimate displayed with a subtle "~estimated" marker.

**Map Export (PLAN-05)**
- D-08: Export to **both Apple Maps and Google Maps** via URL schemes. No SDKs or API keys.
- D-09: **Adaptive format** — emit a single multi-waypoint driving route when the stop count is within the target app's waypoint limit; otherwise fall back to an ordered destinations list.

**Multi-Day Grouping (PLAN-02)**
- D-10: **Geographic clustering → ordered days.** Cluster the region's saved places into N geographic groups (one per day), order the clusters into a sensible day sequence, and order stops within each day to minimize cross-day driving.
- D-11: Must-include pins are **anchored to their nearest cluster**, then each day is built around its anchor(s).
- D-12: Days get **geographic auto-labels** derived from the dominant locality/region, editable by the user.

**Claude's Discretion (locked sensibly)**
- D-13: A generated itinerary is a **draft until the user explicitly saves it**. Saved trips persist as new `TripPlan` + `ItineraryItem` models added in an **additive `SchemaV4`**. Background generation/persistence via `@ModelActor`.
- D-14: **Manual editing (PLAN-04):** drag-reorder stops, add a saved place, remove a stop; itinerary recalculates drive times after each edit.
- D-15: **Mark Trip Complete (PLAN-06):** sets each itinerary stop's `SavedPlace` visited status and stamps the trip's end date, reusing the existing visited/tracking flow.
- D-16: **Deterministic, on-device planner — no live AI calls** this phase. Keep the `PlannerEngine` protocol boundary clean so an AI-backed implementation could slot in later.
- D-17: Planner UI lives in the **existing Planner tab** (`PlannerView` stub). Trip route shown on a MapKit map via `Marker` + `MapPolyline`; all styling through theme tokens.

### Claude's Discretion
All major implementation choices are locked via D-13..D-17 above. Within those constraints, Claude chooses: clustering algorithm details, sortIndex strategy for ItineraryItem ordering, exact haversine fallback speed constant, backtracking threshold constant, feasibility overpacked-stops threshold, and unit test file structure.

### Deferred Ideas (OUT OF SCOPE)
- AI-backed itinerary generation / feasibility analysis
- Transport modes beyond driving (transit, cycling, walking)
- Opening-hours / time-of-day scheduling of stops
- Group / collaborative trip planning
- PDF and shareable-link export
</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| PLAN-01 | User can generate a day trip from saved places near a starting point ("what can I hit today from here?") | Day-trip assembly section: haversine sort by distance from origin, nearest-neighbor ordering, MKDirections refinement |
| PLAN-02 | User can build a multi-day trip from saved places in a chosen region — selects start location, number of days, and must-include pins | Geographic clustering section: k-means variant seeded from must-include anchors, sortIndex for day order |
| PLAN-03 | App flags feasibility issues: too much driving per day, overpacked stops, backtracking | Feasibility heuristics section: three pure functions, all unit-testable |
| PLAN-04 | User can manually add, remove, or reorder stops in a built trip | Manual editing section: List .onMove / .onDelete, sortIndex update, hybrid recalc |
| PLAN-05 | User can export a trip as a route to Apple Maps or Google Maps (destinations list / driving directions) | Map export section: MKMapItem.openMaps, Google Maps web URL with waypoints pipe syntax |
| PLAN-06 | User can mark a trip as completed; visited places in the trip update their visited status | Mark-complete section: PlaceStatus.visited update, CompletionRecord stamp, existing markVisited pattern |
</phase_requirements>

---

## Summary

Phase 5 builds a deterministic on-device trip planner on top of the existing SwiftData/CloudKit foundation. The five principal technical domains are: (1) the MKDirections routing wrapper — first use of MKDirections in the app, with a strict mockable-protocol requirement; (2) geographic clustering for multi-day itineraries — a pure-function, unit-testable algorithm; (3) SchemaV4 additive migration — adding TripPlan/ItineraryItem @Model types without a migrationPlan, following the frozen-schema playbook; (4) map-app URL export — both Apple Maps (MKMapItem API) and Google Maps (web URL with pipe-delimited waypoints); and (5) the PlannerEngine protocol extension — refining the existing stub to cover multi-day generation and feasibility while keeping the boundary clean for a future AI layer.

**Key iOS 26 discovery:** `MKPlacemark(coordinate:)` and `MKMapItem(placemark:)` are **deprecated in iOS 26**. The new API for constructing a coordinate-based MKMapItem is `MKMapItem(location: CLLocation, address: MKAddress?)`. Failure to use the new API will produce deprecation warnings in every routing call. `[VERIFIED: iOS 26.2 SDK header MKMapItem.h]`

**Key Swift 6 finding:** `CLLocationCoordinate2D` passes cleanly as `Sendable` under `SWIFT_STRICT_CONCURRENCY = complete` with the iOS 26.2 SDK. The `PlannerEngine.swift` comment warning about this can be resolved with a note rather than a `Coordinate` wrapper struct. `[VERIFIED: xcrun compile test, iOS 26.2 SDK]`

**Primary recommendation:** Build the planner as a pure-function `DefaultPlannerEngine` that conforms to a widened `PlannerEngine` protocol, wrap `MKDirections` behind a `RoutingService` protocol with a `MockRoutingService` for tests, and add `TripPlan`/`ItineraryItem` as a plan-less `SchemaV4` with `sortIndex: Int` on `ItineraryItem` to preserve stop order.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Day-trip generation (PLAN-01) | App logic (PlannerEngine) | — | Pure computation on SavedPlace coordinate data; no network required for core generation |
| Multi-day clustering (PLAN-02) | App logic (PlannerEngine) | — | Deterministic geographic algorithm, on-device, no server |
| Feasibility checks (PLAN-03) | App logic (FeasibilityEngine or PlannerEngine) | — | Pure functions on distance/time data; no I/O |
| Drive-time estimation — haversine | App logic (pure function) | — | Math, no external dependency |
| Drive-time refinement — MKDirections | Service layer (RoutingService protocol) | Apple Maps servers | Network call; must be behind mockable wrapper |
| Trip persistence (TripPlan / ItineraryItem) | Database (SwiftData SchemaV4) | CloudKit private DB | User-owned data; follows established @ModelActor pattern |
| Manual stop editing (PLAN-04) | UI + App logic | Service layer (drive-time recalc) | SwiftUI List .onMove/.onDelete triggers recalc |
| Route visualization (MapPolyline) | Frontend (SwiftUI Map) | — | Purely a rendering concern |
| Map-app export (PLAN-05) | App logic (URL construction) | Apple Maps / Google Maps apps | URL scheme invocation; no SDK, no keys |
| Mark-trip-complete (PLAN-06) | App logic + Database | — | Status update on SavedPlace; reuses existing markVisited free function pattern |

---

## Standard Stack

### Core (all already in the project — zero new packages)

| Technology | Version | Purpose | Why Standard |
|------------|---------|---------|--------------|
| SwiftData `@Model` | iOS 26 | TripPlan, ItineraryItem persistence | Project mandate; used in all prior phases |
| CloudKit private DB | iOS 26 | Sync TripPlan/ItineraryItem | Flows automatically via `ModelConfiguration(cloudKitDatabase: .automatic)` |
| `@ModelActor` | iOS 17+ | Background trip save | Established pattern in NPSDataActor, ImportBatchActor |
| `MKDirections` | iOS 7+ / iOS 26 new APIs | Per-leg drive-time refinement | Apple-native, no API key, free |
| `MKMapItem(location:address:)` | iOS 26 | Coordinate → MKMapItem for MKDirections | New iOS 26 API; `MKPlacemark(coordinate:)` deprecated iOS 26 |
| `MKDirections.Response` → `MKRoute` | iOS 7+ | `expectedTravelTime`, `distance`, `polyline` | The verified response shape |
| `MapPolyline` (SwiftUI) | iOS 17+ | Route line on planner map | Confirmed `MapContent` protocol; `.stroke(color, lineWidth:)` modifier |
| `MKMapItem.openMaps(with:launchOptions:)` | iOS 6+ | Apple Maps multi-stop export | Apple-native, no URL parsing edge cases |
| Google Maps web URL | — | Google Maps export with waypoints | No SDK; web URL works on iOS whether or not the app is installed |
| CoreLocation (`CLLocation`, `CLLocationCoordinate2D`) | iOS 2+ | Haversine and MKDirections input | Standard; `CLLocationCoordinate2D` is `Sendable` — verified |

### No New Third-Party Packages

This phase adds zero external dependencies. All required functionality is covered by Apple frameworks already in the project. `[VERIFIED: framework audit]`

---

## Package Legitimacy Audit

**Not applicable.** Phase 5 installs no new packages. All APIs are Apple system frameworks already linked to the project.

---

## Architecture Patterns

### System Architecture Diagram

```
User Input (start point / region / must-include pins)
          │
          ▼
  PlannerEngine (protocol: Sendable)
  ┌─────────────────────────────────────┐
  │  DefaultPlannerEngine               │
  │  ┌──────────────────────────────┐   │
  │  │  1. Filter SavedPlaces       │   │
  │  │     by radius / region       │   │
  │  │                              │   │
  │  │  2. Day-trip: sort by dist   │   │
  │  │     from origin → greedy NNS │   │
  │  │     → cap at 4-5 stops       │   │
  │  │                              │   │
  │  │  3. Multi-day: k-means-lite  │   │
  │  │     cluster → anchor must-   │   │
  │  │     include → sequence days  │   │
  │  │     → NNS within each day    │   │
  │  │                              │   │
  │  │  4. FeasibilityEngine        │   │
  │  │     (pure functions)         │   │
  │  └──────────────────────────────┘   │
  └─────────────────────────────────────┘
          │ returns [DraftItinerary]
          ▼
  RoutingService (protocol: Sendable)        ◄─── MockRoutingService (tests)
  ┌────────────────────────────────────┐
  │  DefaultRoutingService             │
  │  ┌─────────────────────────────┐   │
  │  │ haversine(from:to:) → secs  │   │  ← instant (synchronous)
  │  │ MKDirections.calculate()    │   │  ← refined (async, falls back)
  │  └─────────────────────────────┘   │
  └────────────────────────────────────┘
          │
          ▼
  ItineraryDraftView (UI)
  ┌─────────────────────────────────────────────────┐
  │  RouteMapView (Map + MapPolyline + Marker pins) │
  │  DaySection list → ItineraryStopRow             │
  │  DriveTimePill (haversine → refined silently)   │
  │  FeasibilityBannerView (warn-only)              │
  └─────────────────────────────────────────────────┘
          │ "Save Trip"
          ▼
  TripPlanActor (@ModelActor)
  ┌──────────────────────────────────┐
  │  Insert TripPlan + ItineraryItem │
  │  modelContext.save()             │  ← explicit save required
  └──────────────────────────────────┘
          │                              ◄── CloudKit syncs automatically
          ▼
  SwiftData (SchemaV4) ─────────────────► CloudKit private DB

  "Export Route"
          │
          ▼
  MapExportService (pure functions)
  ┌──────────────────────────────────┐
  │  Apple Maps: MKMapItem.openMaps  │
  │  Google Maps: web URL + waypoints│
  └──────────────────────────────────┘
          │
          ▼
  Apple Maps app / Google Maps app / Safari
```

### Recommended Project Structure (Phase 5 additions)

```
TripTracker/
  Features/
    Planner/
      PlannerView.swift               ← replace stub
      DayTripSetupView.swift
      MultiDaySetupView.swift
      ItineraryDraftView.swift
      TripDetailView.swift
      Components/
        TripCardView.swift
        ItineraryStopRow.swift
        DaySection.swift
        FeasibilityBannerView.swift
        RouteMapView.swift
        DriveTimePill.swift
        ExportTripSheet.swift
  Models/
    SchemaV4.swift                    ← TripPlan + ItineraryItem (additive)
  Services/
    PlannerEngine.swift               ← extend protocol + DefaultPlannerEngine
    RoutingService.swift              ← NEW: MKDirections wrapper protocol
    MapExportService.swift            ← NEW: URL construction, pure functions
    TripPlanActor.swift               ← NEW: @ModelActor for saves
  Core/
    FeasibilityEngine.swift           ← NEW: pure free functions
TripTrackerTests/
  Mocks/
    MockPlannerEngine.swift           ← extend existing mock
    MockRoutingService.swift          ← NEW
  PlannerTests/
    DayTripGenerationTests.swift      ← NEW
    MultiDayClusteringTests.swift     ← NEW
    FeasibilityTests.swift            ← NEW
    MapExportTests.swift              ← NEW
    SchemaV4Tests.swift               ← NEW
```

---

## Research Area 1: MKDirections — Drive-Time Refinement

### API Shape (iOS 26, verified from SDK headers)

```swift
// Source: iOS 26.2 SDK MKDirections.h, MKDirectionsResponse.h, MKMapItem.h

// STEP 1: Build source/destination using NEW iOS 26 API
// MKPlacemark(coordinate:) is DEPRECATED in iOS 26 — do NOT use
let sourceItem = MKMapItem(
    location: CLLocation(latitude: lat, longitude: lon),
    address: nil   // MKAddress? — nil is fine for coordinate-only items
)

// STEP 2: Configure request
let request = MKDirections.Request()
request.source = sourceItem
request.destination = destinationItem
request.transportType = .automobile  // MKDirectionsTransportType

// STEP 3: Calculate (async — already bridges completion handler to async)
let directions = MKDirections(request: request)
let response = try await directions.calculate()  // → MKDirections.Response

// STEP 4: Read results
let route = response.routes.first
let travelTime: TimeInterval = route?.expectedTravelTime ?? 0  // seconds
let distanceMeters: CLLocationDistance = route?.distance ?? 0

// ETA-only (lighter call — no polyline)
let etaResponse = try await directions.calculateETA()  // → MKETAResponse
let eta: TimeInterval = etaResponse.expectedTravelTime
```

**MKRoute properties confirmed (iOS 26.2 SDK MKDirectionsResponse.h):**
- `expectedTravelTime: TimeInterval` — seconds
- `distance: CLLocationDistance` — meters
- `polyline: MKPolyline` — detailed geometry
- `hasTolls: Bool` (iOS 16+), `hasHighways: Bool` (iOS 16+)

**MKETAResponse properties confirmed:**
- `expectedTravelTime: TimeInterval`
- `distance: CLLocationDistance` (iOS 9+)
- `expectedArrivalDate: Date`, `expectedDepartureDate: Date`

### Throttle / Concurrency Constraint

From the iOS 26 SDK `MKDirections.h` comment (directly in header):
> "Any calls to -calculateDirectionsWithCompletionHandler: or calculateETAWithCompletionHandler while -[MKDirections isCalculating] will fail."

**Implication:** Each `MKDirections` instance can only have one in-flight request. For multi-leg routes (N stops → N-1 legs), create a **separate `MKDirections` instance per leg** or serialize requests. Do NOT reuse one `MKDirections` object for concurrent calls.

**Strategy for multi-leg refinement:**
```swift
// Correct: one MKDirections per leg, in sequence or parallel with separate instances
let legResults = try await withThrowingTaskGroup(of: (Int, TimeInterval).self) { group in
    for (index, leg) in legs.enumerated() {
        group.addTask {
            let d = MKDirections(request: leg.request)
            let resp = try await d.calculate()
            return (index, resp.routes.first?.expectedTravelTime ?? 0)
        }
    }
    var results: [(Int, TimeInterval)] = []
    for try await result in group { results.append(result) }
    return results
}
```

### iOS 26 Deprecation: MKPlacemark

`[VERIFIED: iOS 26.2 SDK MKMapItem.h]`

```
MKMapItem(placemark: MKPlacemark(coordinate: coord))  // DEPRECATED iOS 26 — produces warning
MKMapItem(location: CLLocation(latitude: lat, longitude: lon), address: nil)  // CORRECT iOS 26
```

The `MKPlacemark` class itself is deprecated for use in directions; use `MKMapItem.location` and `MKMapItem.address` instead. This is a genuine iOS 26 breaking change for any code that previously built MKMapItem from coordinates via MKPlacemark.

### CLLocationCoordinate2D Sendable Status

`[VERIFIED: xcrun compile test with -strict-concurrency=complete, iOS 26.2 SDK]`

`CLLocationCoordinate2D` compiles cleanly as `Sendable` under `SWIFT_STRICT_CONCURRENCY = complete`. The warning in `PlannerEngine.swift` is moot — no `Coordinate` wrapper struct is needed. The existing `PlannerEngine` protocol signature using `CLLocationCoordinate2D` is correct.

### MKDirections Sendable Status

`[VERIFIED: xcrun compile test with -strict-concurrency=complete, iOS 26.2 SDK]`

`MKDirections` can be constructed and used inside a Swift `actor` without Sendable errors. Internally it is an Objective-C class but its async bridge is concurrency-safe on iOS 26.

### RoutingService Protocol (D-06)

```swift
// Source: design derived from verified MKDirections API shape

/// Mockable boundary for all drive-time computation.
/// Unit tests inject MockRoutingService — no live MKDirections calls.
protocol RoutingService: Sendable {
    /// Haversine estimate — synchronous, instant, always available.
    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval

    /// MKDirections-refined drive time — async, may throw if unavailable.
    /// Callers must handle failure and fall back to estimatedDriveTime.
    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval
}

struct DefaultRoutingService: RoutingService {
    func estimatedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> TimeInterval {
        let meters = haversineMeters(from: from, to: to)
        return meters / 55_000 * 3600  // ~55 km/h average road speed
    }

    func refinedDriveTime(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async throws -> TimeInterval {
        let req = MKDirections.Request()
        req.source = MKMapItem(location: CLLocation(latitude: from.latitude, longitude: from.longitude), address: nil)
        req.destination = MKMapItem(location: CLLocation(latitude: to.latitude, longitude: to.longitude), address: nil)
        req.transportType = .automobile
        let d = MKDirections(request: req)
        let resp = try await d.calculate()
        guard let route = resp.routes.first else { throw RoutingError.noRoute }
        return route.expectedTravelTime
    }
}
```

**Haversine constant note:** 55 km/h is a reasonable generic road-speed average for planning. For road-trip-style US itineraries the actual average is typically higher, but 55 km/h errs conservative (avoids under-estimating drive times in feasibility checks). This constant should be a named constant `RoutingConstants.avgSpeedMPS` for testability.

---

## Research Area 2: Geographic Clustering (D-10/D-11/D-12)

### Algorithm Choice

**Simple geographic clustering (no ML, deterministic):**

Use a seeded k-means variant where the number of clusters equals the number of days (`k = numDays`), seeded by must-include pin coordinates rather than random initialization. This ensures determinism and that must-include pins anchor their respective days (D-11).

**Algorithm outline (pure function, unit-testable):**

```swift
// Source: algorithm design from research; adapted from k-means literature

func clusterPlaces(
    _ places: [SavedPlace],
    intoDayCount numDays: Int,
    mustInclude: [SavedPlace]
) -> [[SavedPlace]] {
    guard numDays > 0, !places.isEmpty else { return [] }

    // Step 1: Seed centroids from must-include pins (up to numDays anchors)
    // Remaining centroids: farthest-point heuristic from seeded set
    var centroids = seedCentroids(mustInclude: mustInclude, allPlaces: places, k: numDays)

    // Step 2: Assign each place to nearest centroid (Euclidean lat/lon approx)
    // Lloyd's algorithm, max 20 iterations for determinism
    var clusters = [[SavedPlace]](repeating: [], count: numDays)
    for _ in 0..<20 {
        clusters = assign(places, toCentroids: centroids)
        let newCentroids = clusters.map { centroid(of: $0) ?? centroids[0] }
        if newCentroids == centroids { break }
        centroids = newCentroids
    }

    // Step 3: Order clusters into day sequence (nearest-neighbor on cluster centroids)
    // Step 4: Order stops within each day (greedy nearest-neighbor from previous stop)
    return orderClusters(clusters, centroids: centroids)
}
```

**Key properties:**
- Deterministic given the same input (seed from must-include anchors, not random)
- Max 20 iterations prevents non-termination
- Pure function — no SwiftData context, takes `[SavedPlace]` structs/value-type snapshots
- Testable with synthetic coordinate arrays

### Must-Include Anchoring (D-11)

```swift
func seedCentroids(mustInclude: [SavedPlace], allPlaces: [SavedPlace], k: Int) -> [CLLocationCoordinate2D] {
    var seeds: [CLLocationCoordinate2D] = mustInclude
        .compactMap { $0.coordinate }  // coordinate: CLLocationCoordinate2D? from lat/lon
        .prefix(k)
        .map { $0 }

    // Fill remaining centroids with farthest-point initialization
    while seeds.count < k {
        let farthest = allPlaces
            .compactMap(\.coordinate)
            .max(by: { a, b in
                seeds.map { haversineMeters(from: a, to: $0) }.min()! <
                seeds.map { haversineMeters(from: b, to: $0) }.min()!
            })
        if let f = farthest { seeds.append(f) } else { break }
    }
    return seeds
}
```

### Day Auto-Labels (D-12)

```swift
// Derive dominant locality from the cluster's places
func dayLabel(for cluster: [SavedPlace], dayNumber: Int) -> String {
    let localities = cluster.compactMap(\.locality).filter { !$0.isEmpty }
    let dominant = localities
        .reduce(into: [:]) { $0[$1, default: 0] += 1 }
        .max(by: { $0.value < $1.value })?.key
    if let loc = dominant {
        return "Day \(dayNumber) — \(loc)"
    }
    let regions = cluster.compactMap(\.region).filter { !$0.isEmpty }
    if let region = regions.first {
        return "Day \(dayNumber) — \(region)"
    }
    return "Day \(dayNumber)"
}
```

### Day-Trip Nearest-Neighbor Stop Ordering (D-01)

```swift
// Greedy nearest-neighbor from origin
func orderStops(_ places: [SavedPlace], from origin: CLLocationCoordinate2D) -> [SavedPlace] {
    var remaining = places
    var ordered: [SavedPlace] = []
    var current = origin
    while !remaining.isEmpty {
        guard let nearest = remaining.min(by: {
            haversineMeters(from: current, to: $0.coordinate ?? origin) <
            haversineMeters(from: current, to: $1.coordinate ?? origin)
        }) else { break }
        ordered.append(nearest)
        current = nearest.coordinate ?? current
        remaining.removeAll { $0.id == nearest.id }
    }
    return ordered
}
```

### Coordinate Computed Property

`SavedPlace` stores `latitude: Double?` and `longitude: Double?` in SchemaV3. Add a convenience computed property (not stored — no schema change):

```swift
// Add in a SavedPlace extension file, not in SchemaV4
extension SavedPlace {
    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lon = longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}
```

---

## Research Area 3: Feasibility Heuristics (D-03/D-04/D-05)

All three checks are pure functions with no I/O. Unit-testable in isolation.

### Check 1: Excessive Driving

```swift
// Source: algorithm design

struct FeasibilityWarning: Equatable {
    enum Kind: Equatable { case excessiveDriving, overpackedStops, backtracking(stopIndex: Int) }
    let kind: Kind
    let message: String
}

/// D-03: configurable threshold, default ~6h = 21600 seconds
func checkExcessiveDriving(
    totalDriveSeconds: TimeInterval,
    thresholdSeconds: TimeInterval = 6 * 3600
) -> FeasibilityWarning? {
    guard totalDriveSeconds > thresholdSeconds else { return nil }
    let hours = totalDriveSeconds / 3600
    return FeasibilityWarning(kind: .excessiveDriving,
        message: "~\(String(format: "%.1f", hours))h driving — long day")
}
```

### Check 2: Overpacked Stops

```swift
/// Flag days with more stops than a reasonable person can experience
/// Default threshold: >7 stops (4–5 is ideal, 6 is tight, 7+ is overpacked)
func checkOverpackedStops(
    stopCount: Int,
    threshold: Int = 7
) -> FeasibilityWarning? {
    guard stopCount >= threshold else { return nil }
    return FeasibilityWarning(kind: .overpackedStops,
        message: "\(stopCount) stops may be tight")
}
```

### Check 3: Backtracking Heuristic (D-05)

The backtracking check flags a stop that would require doubling back significantly relative to the overall route direction. Use a simple dot-product direction heuristic:

```swift
/// A stop "backtracks" if removing it would shorten the total route by more
/// than a threshold fraction (default: 40% detour overhead for that leg pair)
func checkBacktracking(
    stops: [CLLocationCoordinate2D],
    detourThreshold: Double = 0.4
) -> [FeasibilityWarning] {
    guard stops.count >= 3 else { return [] }
    var warnings: [FeasibilityWarning] = []
    for i in 1..<(stops.count - 1) {
        let prev = stops[i - 1]
        let curr = stops[i]
        let next = stops[i + 1]
        let directDist = haversineMeters(from: prev, to: next)
        let viaDist = haversineMeters(from: prev, to: curr) + haversineMeters(from: curr, to: next)
        let overhead = (viaDist - directDist) / max(directDist, 1)
        if overhead > detourThreshold * 2 {  // >80% overhead = significant detour
            warnings.append(FeasibilityWarning(kind: .backtracking(stopIndex: i + 1),
                message: "Stop \(i + 1) adds significant backtrack"))
        }
    }
    return warnings
}
```

**Backtracking threshold rationale:** A 40% detour overhead per leg is already within normal routing variation. A 2× multiplier (80%) catches genuine out-of-the-way stops without false positives on organic routes. This constant is named and unit-testable.

---

## Research Area 4: SchemaV4 Additive Migration (D-13)

### Pattern (follows frozen-schema playbook from project memory)

**Rule:** Never pass `migrationPlan:` to `ModelContainer`. Adding new `@Model` types is a plan-less additive migration — SwiftData handles it automatically as long as all new fields have property-level defaults and all relationships are optional.

```swift
// Source: established pattern from SchemaV3.swift + FitnessTracker playbook

enum SchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV4.SavedPlace.self,    // FROZEN copy of SchemaV3.SavedPlace
            SchemaV4.NationalPark.self,  // FROZEN copy
            SchemaV4.Trail.self,         // FROZEN copy
            SchemaV4.CompletionRecord.self, // FROZEN copy
            SchemaV4.TripPlan.self,      // NEW
            SchemaV4.ItineraryItem.self, // NEW
        ]
    }
}
```

### TripPlan Model

```swift
@Model
final class TripPlan {
    var id: UUID = UUID()
    var title: String = ""
    var startDate: Date?              // Optional — draft may not have dates
    var endDate: Date?
    var regionName: String = ""       // Used for display (e.g., "Southern Utah")
    var isCompleted: Bool = false
    var completedAt: Date?
    var createdAt: Date = Date.distantPast
    var updatedAt: Date = Date.distantPast

    // CloudKit: to-many relationships must be optional
    @Relationship(deleteRule: .cascade) var items: [ItineraryItem]? = []

    init() {}
}
```

### ItineraryItem Model

```swift
@Model
final class ItineraryItem {
    var id: UUID = UUID()
    var sortIndex: Int = 0            // Preserves stop order (see sortIndex pattern)
    var dayNumber: Int = 0            // 0 = day trip; 1+ = multi-day day number
    var dayLabel: String = ""         // "Day 1 — Zion area" (editable)
    var savedPlaceID: UUID = UUID()   // Reference via ID, not @Relationship to SavedPlace
    // Note: use UUID reference, not @Relationship, to avoid CloudKit cascade issues
    // when SavedPlace might be deleted independently of the trip
    var estimatedDriveTimeSeconds: Double = 0
    var isRefined: Bool = false       // true when MKDirections confirmed this leg
    var notes: String = ""

    // Back-reference to TripPlan (inverse of TripPlan.items)
    @Relationship var plan: TripPlan?

    init() {}
}

// Top-level type alias
typealias TripPlan = SchemaV4.TripPlan
typealias ItineraryItem = SchemaV4.ItineraryItem
```

### sortIndex Pattern (preserving stop order)

`[VERIFIED: pattern from SwiftData community research — relational DBs do not guarantee array order]`

SwiftData relationships backed by CloudKit do not guarantee array retrieval order. The `sortIndex: Int` property on `ItineraryItem` solves this:

```swift
// In TripPlan: computed sorted accessor
var orderedItems: [ItineraryItem] {
    (items ?? []).sorted { $0.sortIndex < $1.sortIndex }
}

// When reordering stops, update sortIndex on all items
func reorderItems(_ items: [ItineraryItem]) {
    for (index, item) in items.enumerated() {
        item.sortIndex = index
    }
}
```

### CloudKit Relationship Rules

`[VERIFIED: SwiftData+CloudKit research]`

- `@Relationship(deleteRule: .cascade)` — use cascade for TripPlan → ItineraryItem (when trip is deleted, items are deleted)
- All relationship arrays must be declared optional: `var items: [ItineraryItem]? = []`
- Never use `.deleteRule: .deny` (CloudKit incompatible — established project rule)
- ItineraryItem's `savedPlaceID: UUID` is an ID reference, not a `@Relationship` to `SavedPlace` — this avoids complications when a SavedPlace is independently deleted while the trip still exists

### TripTrackerApp.swift Schema Update

```swift
// In TripTrackerApp.swift — replace SchemaV3.models with SchemaV4.models
let schema = Schema(SchemaV4.models)
```

**Test container pitfall (from project memory):** Test containers must register the schema version the test body fetches. When adding SchemaV4 to `TripTrackerApp.swift`, update test container helpers in `MarkVisitedTests.swift` etc. to use `Schema(SchemaV4.models)` — otherwise the cross-version cast crashes.

```swift
// Updated test helper pattern (update wherever makeContainer() is defined):
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)  // Must match what the test fetches
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

### TripPlanActor

Follows the `ImportBatchActor` / `NPSDataActor` pattern exactly:

```swift
@ModelActor
actor TripPlanActor {
    func savePlan(_ draft: DraftItinerary) throws {
        let plan = TripPlan()
        plan.title = draft.title
        plan.regionName = draft.regionName
        // ...populate fields...
        modelContext.insert(plan)

        for (index, stop) in draft.stops.enumerated() {
            let item = ItineraryItem()
            item.sortIndex = index
            item.savedPlaceID = stop.placeID
            item.estimatedDriveTimeSeconds = stop.driveTimeSeconds
            plan.items?.append(item)
            modelContext.insert(item)
        }
        // REQUIRED: background ModelActor contexts do not autosave
        try modelContext.save()
    }
}
```

---

## Research Area 5: Map-App URL Export (D-08/D-09)

### Apple Maps Export

`[VERIFIED: MKMapItem.openMaps documentation + community research]`

Use `MKMapItem.openMaps(with:launchOptions:)` — the native API for launching Apple Maps with multiple stops. This is more robust than URL construction because it handles coordinate encoding automatically and adapts to the installed Maps version.

```swift
// Source: Apple Developer Documentation — MKMapItem

func exportToAppleMaps(stops: [CLLocationCoordinate2D]) {
    let mapItems = stops.map { coord in
        MKMapItem(location: CLLocation(latitude: coord.latitude, longitude: coord.longitude),
                  address: nil)
    }
    let options: [String: Any] = [
        MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault
    ]
    MKMapItem.openMaps(with: mapItems, launchOptions: options)
}
```

**Behavior with multiple items:** When called with 2 items + `MKLaunchOptionsDirectionsModeKey`, Apple Maps shows directions from item[0] to item[1]. With 3+ items, the behavior is that Maps displays all pins but **does not guarantee a multi-stop route chain** — it opens directions between the first and last item. `[ASSUMED — exact multi-item behavior beyond 2 stops not documented authoritatively]`

**Practical implication for D-09:** For trips with 3+ stops, supplement `openMaps(with:)` with a URL fallback that uses the maps.apple.com daddr parameter chain, or accept that Apple Maps opens with all pins visible (user completes routing manually). Given the adaptive format intent of D-09, the safe path is: 2-stop trips use `openMaps` with directions mode; 3+ stops fall back to an ordered list display.

### Apple Maps URL (legacy but functional for 2-stop)

```swift
// Documented parameter: saddr= start, daddr= destination, dirflg=d for driving
// Source: Apple archived Map Links documentation
func appleMapsURL(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> URL? {
    var components = URLComponents(string: "https://maps.apple.com/")
    components?.queryItems = [
        URLQueryItem(name: "saddr", value: "\(from.latitude),\(from.longitude)"),
        URLQueryItem(name: "daddr", value: "\(to.latitude),\(to.longitude)"),
        URLQueryItem(name: "dirflg", value: "d")
    ]
    return components?.url
}
```

**Note on unified Maps URLs:** Apple introduced a new unified Maps URL schema in iOS 18.4 (per Apple DTS engineer comment in developer forums). The exact multi-waypoint parameter format for the unified schema was not accessible in documentation during this research session. The `MKMapItem.openMaps(with:launchOptions:)` API approach avoids this uncertainty entirely for in-app export. `[ASSUMED — unified URL multi-waypoint parameters not verified]`

### Google Maps Export

`[VERIFIED: Google Maps URL documentation — developers.google.com/maps/documentation/urls/get-started]`

```swift
// Google Maps web URL — works in browser AND opens the app if installed
// No canOpenURL / LSApplicationQueriesSchemes required for the web URL fallback

func googleMapsURL(stops: [CLLocationCoordinate2D]) -> URL? {
    guard stops.count >= 2 else { return nil }
    let origin = stops.first!
    let destination = stops.last!
    let waypoints = stops.dropFirst().dropLast()  // intermediate stops

    var components = URLComponents(string: "https://www.google.com/maps/dir/")
    var items: [URLQueryItem] = [
        URLQueryItem(name: "api", value: "1"),
        URLQueryItem(name: "origin", value: "\(origin.latitude),\(origin.longitude)"),
        URLQueryItem(name: "destination", value: "\(destination.latitude),\(destination.longitude)"),
        URLQueryItem(name: "travelmode", value: "driving"),
    ]
    if !waypoints.isEmpty {
        let waypointString = waypoints
            .map { "\($0.latitude),\($0.longitude)" }
            .joined(separator: "|")   // Pipe delimiter — Google Maps docs
        items.append(URLQueryItem(name: "waypoints", value: waypointString))
    }
    components?.queryItems = items
    return components?.url
}
```

**Google Maps waypoint limits:** Up to 3 waypoints on mobile browsers (total route: origin + 3 waypoints + destination = 5 stops), up to 9 waypoints otherwise. `[VERIFIED: Google Maps URL documentation]`

**For D-09 adaptive format:** A trip with ≤5 stops total uses the waypoints URL. A trip with 6+ stops presents all stops as an ordered list in the export sheet with a note that the user can open them individually.

### comgooglemaps:// Native App Scheme

The `comgooglemaps://` scheme supports only single `saddr`/`daddr` pairs — no waypoints. `[VERIFIED: Google Maps iOS URL scheme docs]` The Google Maps web URL (`https://www.google.com/maps/dir/`) is the correct path for multi-stop export and works whether or not the app is installed.

**LSApplicationQueriesSchemes:** Not required for the web URL path (Safari handles it). Only needed if using `canOpenURL("comgooglemaps://")` as an installed-app check. Since TripTracker exports via web URL to avoid the no-waypoints limitation, `LSApplicationQueriesSchemes` is not needed.

### MapExportService (pure functions)

```swift
struct MapExportService {
    static func appleMapItems(from stops: [CLLocationCoordinate2D]) -> [MKMapItem] {
        stops.map { MKMapItem(location: CLLocation(latitude: $0.latitude, longitude: $0.longitude), address: nil) }
    }

    static func googleMapsURL(stops: [CLLocationCoordinate2D]) -> URL? {
        // (as above)
    }

    static func openAppleMaps(stops: [CLLocationCoordinate2D]) {
        let items = appleMapItems(from: stops)
        let options = [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault] as [String: Any]
        MKMapItem.openMaps(with: items, launchOptions: options)
    }
}
```

URL construction functions are pure and unit-testable. The `open*` launch functions are not unit-testable (system call).

---

## Research Area 6: PlannerEngine Protocol Extension (D-16)

### Extended Protocol

```swift
// Source: extends existing TripTracker/Services/PlannerEngine.swift

/// Sendable: confirmed — CLLocationCoordinate2D is Sendable under Swift 6 strict concurrency
protocol PlannerEngine: Sendable {
    // Existing (preserve exact signature)
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier]

    // NEW: multi-day itinerary generation
    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]]  // Array of days; each day is ordered stop IDs
}
```

**Note:** `PersistentIdentifier` is used throughout (matching existing pattern) so the engine does not hold live SwiftData object references across actor boundaries. The caller resolves IDs to objects using the main context.

### MockPlannerEngine Extension

```swift
// Extend existing MockPlannerEngine.swift
extension MockPlannerEngine {
    // Add stub for generateMultiDayTrip
    var stubbedMultiDayResult: [[PersistentIdentifier]] = []

    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]] {
        if let error = stubbedError { throw error }
        return stubbedMultiDayResult
    }
}
```

---

## Research Area 7: MapPolyline Route Rendering (D-17)

`[VERIFIED: www.createwithswift.com/using-mappolyline-overlays-in-mapkit-with-swiftui]`

```swift
// SwiftUI Map with route polyline and Marker pins

Map {
    // Route line
    MapPolyline(coordinates: orderedCoordinates)
        .stroke(theme.colors.accent, lineWidth: 3)

    // Stop pins (Marker — consistent with MAP-08 project rule)
    ForEach(stops.indices, id: \.self) { index in
        let stop = stops[index]
        Marker(stop.name, coordinate: stop.coordinate ?? .init())
            .tint(index == 0 ? theme.colors.accent : theme.colors.textSecondary)
    }
}
.mapStyle(.standard)
```

**MapPolyline init options (confirmed):**
- `MapPolyline(coordinates: [CLLocationCoordinate2D])` — array of coordinates
- `MapPolyline(route: MKRoute)` — directly from MKDirections response (convenient for rendering the refined route)
- Styling: `.stroke(Color, lineWidth: CGFloat)` or `.stroke(Gradient, style: StrokeStyle)`

**Using MKRoute polyline directly:**

```swift
// After MKDirections refine, use MapPolyline(route:) for accuracy
if let route = refinedRoute {
    MapPolyline(route: route).stroke(theme.colors.accent, lineWidth: 3)
} else {
    MapPolyline(coordinates: orderedCoordinates).stroke(theme.colors.accent.opacity(0.6), lineWidth: 2)
}
```

This automatically uses the real road geometry when available, falling back to straight-line haversine for the draft state.

---

## Research Area 8: Manual Editing (D-14, PLAN-04)

`[VERIFIED: SwiftUI .onMove/.onDelete docs + sarunw.com]`

```swift
// SwiftUI List drag-reorder and delete
// .onMove and .onDelete only work on ForEach, not List directly

List {
    ForEach(stops) { stop in
        ItineraryStopRow(stop: stop)
    }
    .onMove { source, destination in
        stops.move(fromOffsets: source, toOffset: destination)
        updateSortIndexes()
        recalculateDriveTimes()
    }
    .onDelete { offsets in
        stops.remove(atOffsets: offsets)
        updateSortIndexes()
        recalculateDriveTimes()
    }
}
.toolbar {
    EditButton()  // Surfaces drag handles and delete controls
}
```

**EditButton note:** `.onMove` drag handles are only visible in edit mode. The `EditButton()` in the toolbar toggles edit mode. For always-visible reorder handles (without a separate edit mode), use a custom drag gesture — but edit mode with `EditButton()` matches standard iOS UX and is significantly simpler.

**Recalculate after edit:** After any reorder/add/remove, call `recalculateDriveTimes()` which:
1. Immediately updates all `DriveTimePill` labels using haversine (`estimatedDriveTime`)
2. Fires a background `Task` to refresh with `MKDirections` leg-by-leg, updating pills in place

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Drive-time computation | Custom HTTP client for a routing API | `MKDirections.calculate()` | Apple-native, no API key, no billing, async bridge exists |
| Coordinate encoding in URLs | Custom percent-encoding for lat/lon | `URLComponents` + `URLQueryItem` | Handles percent-encoding correctly; prevents injection |
| Route polyline rendering | MKPolyline + UIViewRepresentable | SwiftUI `MapPolyline` | Declarative, confirmed iOS 17+, `.stroke()` modifier works |
| Order preservation | Custom ordered set type | `sortIndex: Int` on ItineraryItem | Reliable with CloudKit; standard SwiftData pattern |
| Google Maps multi-stop export | Parse and deep-link into Google Maps app | Google Maps web URL | `comgooglemaps://` doesn't support waypoints; web URL always works |
| MapItem construction | `MKPlacemark(coordinate:)` | `MKMapItem(location:address:)` | MKPlacemark deprecated iOS 26 |
| Geographic distance | Third-party geometry library | Haversine formula (8-line function) | No dependency; sufficient accuracy for trip planning (< 0.5% error for distances < 2000 km) |

**Key insight:** MKDirections is a free Apple service requiring no API key. The no-AI constraint means every routing and planning operation is either a pure math function (haversine, clustering, feasibility) or a MapKit call. No backend required for any PLAN-01..06 deliverable.

---

## Common Pitfalls

### Pitfall 1: MKPlacemark Deprecation in iOS 26
**What goes wrong:** Using `MKMapItem(placemark: MKPlacemark(coordinate: coord))` produces deprecation warnings in every routing call on iOS 26.
**Why it happens:** Apple deprecated both `MKPlacemark(coordinate:)` and `MKMapItem(initWithPlacemark:)` in iOS 26. `[VERIFIED: iOS 26.2 SDK MKMapItem.h]`
**How to avoid:** Use `MKMapItem(location: CLLocation(latitude: lat, longitude: lon), address: nil)` everywhere.
**Warning sign:** Xcode deprecation warning `'MKPlacemark' was deprecated in iOS 26.0`.

### Pitfall 2: MKDirections isCalculating — Concurrent Request Failure
**What goes wrong:** Calling `calculate()` on an `MKDirections` instance that is already calculating returns an error (the request silently fails).
**Why it happens:** `MKDirections` is a stateful single-request object — the header explicitly documents this: "Any calls while -[MKDirections isCalculating] will fail."
**How to avoid:** Create a **new `MKDirections` instance per leg** when parallelizing multi-leg refinement. Never reuse a single `MKDirections` object.
**Warning sign:** Routing silently returns zero legs for some stops in a multi-stop itinerary.

### Pitfall 3: SwiftData Array Relationship Order Not Guaranteed
**What goes wrong:** `TripPlan.items` retrieves `ItineraryItem` in an unpredictable order from CloudKit-synced store.
**Why it happens:** CloudKit-backed SwiftData relationships are unordered sets at the persistence layer.
**How to avoid:** Always use `sortIndex: Int` on `ItineraryItem` and sort on access via `orderedItems` computed property. Never rely on array insertion order.
**Warning sign:** Multi-stop itinerary renders stops in different order after CloudKit sync.

### Pitfall 4: @Relationship Initialization in @Model Initializer
**What goes wrong:** Setting `plan.items = [item1, item2]` inside the `TripPlan.init()` compiles but fails at runtime — SwiftData relationship assignment in constructors doesn't constitute default values.
**Why it happens:** SwiftData creates the object first, then inserts it into a context; relationship properties can only be assigned post-insert.
**How to avoid:** Use `modelContext.insert(plan)` first, then `plan.items?.append(item)`. Never assign relationships in `init()`.
**Warning sign:** Crash in SwiftData relationship assignment during save.

### Pitfall 5: Test Container Schema Version Mismatch
**What goes wrong:** Existing test helpers using `Schema(SchemaV3.models)` crash with an uncatchable NSException when a test tries to fetch `TripPlan` or `ItineraryItem` (SchemaV4 types).
**Why it happens:** Test container must register the same schema version as the types being fetched.
**How to avoid:** Update all `makeContainer()` helpers to `Schema(SchemaV4.models)` when SchemaV4 lands. This is the cross-version-schema-cast pitfall documented in project memory.
**Warning sign:** `ModelContainer` fatalError or NSException mentioning schema mismatch in test output.

### Pitfall 6: Background ModelActor Context — No Autosave
**What goes wrong:** Trip data is inserted by `TripPlanActor` but never persisted — app restart shows no saved trips.
**Why it happens:** Background `@ModelActor` contexts do NOT autosave. Established project pitfall (Pitfall 7 in Phase 4 RESEARCH).
**How to avoid:** Always call `try modelContext.save()` explicitly at the end of `TripPlanActor.savePlan()`. Pattern matches `ImportBatchActor`.
**Warning sign:** Data visible in UI (from context) disappears after app restart.

### Pitfall 7: SavedPlace.coordinate nil Crash in Clustering
**What goes wrong:** `SavedPlace.latitude` and `.longitude` are `Double?` — a nil coordinate passed to haversine or MKDirections crashes.
**Why it happens:** Places saved before coordinates were populated (or imported with errors) may have nil latitude/longitude.
**How to avoid:** Guard every coordinate access: `guard let coord = place.coordinate else { continue }`. Exclude nil-coordinate places from trip generation entirely, or surface a validation error.
**Warning sign:** Crash in haversine calculation or zero-distance results.

### Pitfall 8: Google Maps URL Character Limit
**What goes wrong:** Long trips with many stops produce a URL exceeding 2048 characters, which some browsers truncate.
**Why it happens:** Each stop adds ~30+ characters to the URL.
**How to avoid:** For the adaptive fallback (D-09), limit waypoints URL to ≤5 total stops (origin + 3 waypoints + destination). Above that, use the ordered list display mode.
**Warning sign:** Google Maps app opens with fewer stops than expected.

---

## Code Examples

### Haversine Distance (pure function)

```swift
// Source: standard haversine formula — verified against known distances

private let earthRadiusMeters: Double = 6_371_000

func haversineMeters(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
    let dLat = (to.latitude - from.latitude) * .pi / 180
    let dLon = (to.longitude - from.longitude) * .pi / 180
    let lat1 = from.latitude * .pi / 180
    let lat2 = to.latitude * .pi / 180
    let a = sin(dLat / 2) * sin(dLat / 2) +
            cos(lat1) * cos(lat2) *
            sin(dLon / 2) * sin(dLon / 2)
    let c = 2 * atan2(sqrt(a), sqrt(1 - a))
    return earthRadiusMeters * c
}
```

### DraftItinerary Value Type

```swift
// Transient draft — not a @Model; lives only in memory until "Save Trip"
struct DraftItinerary {
    var title: String
    var regionName: String
    var stops: [DraftStop]
    var feasibilityWarnings: [FeasibilityWarning]
    var isModified: Bool = false  // true after any manual edit

    struct DraftStop: Identifiable {
        var id: UUID
        var placeID: UUID        // SavedPlace.id
        var name: String
        var coordinate: CLLocationCoordinate2D?
        var driveTimeSeconds: Double   // haversine estimate or refined
        var isRefined: Bool            // true when MKDirections confirmed
        var dayNumber: Int             // 0 = day trip
        var dayLabel: String
    }
}
```

### DriveTimePill Display Logic

```swift
// Per UI-SPEC: "~" prefix when haversine only; no prefix when confirmed
func driveTimeLabel(seconds: TimeInterval, isRefined: Bool) -> String {
    let minutes = Int(seconds / 60)
    if minutes < 60 {
        return "\(isRefined ? "" : "~")\(minutes) min drive"
    } else {
        let hours = minutes / 60
        let remaining = minutes % 60
        let timeStr = remaining > 0 ? "\(hours)h \(remaining)m" : "\(hours)h"
        return "\(isRefined ? "" : "~")\(timeStr) drive"
    }
}
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `MKPlacemark(coordinate:)` | `MKMapItem(location:address:)` | iOS 26 | Required for MKDirections; old approach warns |
| Completion-handler `MKDirections.calculateDirections(completionHandler:)` | `await directions.calculate()` async | iOS 15+ (Concurrency) | Clean Swift 6 integration |
| `CLGeocoder` for reverse geocoding | `MKGeocodingRequest` / `MKReverseGeocodingRequest` | iOS 26 | Not needed this phase but noted |
| Hard-coded stop count cap | User-configurable via Settings (D-03) | Phase 5 decision | Feasibility threshold stored in UserDefaults |

**Deprecated/outdated in iOS 26 (relevant to this phase):**
- `MKPlacemark(coordinate:)` → use `MKMapItem(location:address:)` directly
- `MKMapItem(placemark:)` → use `MKMapItem(location:address:)`
- Completion-handler-based `calculateDirectionsWithCompletionHandler:` → use async `calculate()` bridge

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | Apple Maps `MKMapItem.openMaps(with: [3+ items], launchOptions: directionsMode)` opens all stops as a chain route rather than just first-to-last | Map Export | Export shows only start→end; intermediate stops lost. Mitigation: use ordered list display for 3+ stops per D-09 adaptive fallback |
| A2 | The new Apple Maps unified URL schema (iOS 18.4+) supports multi-waypoint routing via parameters not yet publicly documented | Map Export | If it does support waypoints, we could chain all stops in a URL; if not, the MKMapItem API approach is correct either way |
| A3 | 55 km/h average road speed for haversine estimate is a reasonable default for US road-trip planning | RoutingService | Overestimates drive time on highways (where 100+ km/h is normal), underestimates in cities/mountains. Acceptable for planning; refined by MKDirections |
| A4 | 80% detour overhead threshold for backtracking warning (double the 40% D-05 constant) minimizes false positives | FeasibilityEngine | Too aggressive = too many warnings; too lenient = misses real backtracking. Can tune without API changes |
| A5 | `ItineraryItem` referencing `SavedPlace` via `savedPlaceID: UUID` (not `@Relationship`) is safe for CloudKit | SchemaV4 | If SavedPlace is deleted, ItineraryItem holds a dangling ID. PLAN-06 must guard against nil lookups |

---

## Open Questions

1. **Apple Maps native multi-stop chaining via `openMaps(with:)`**
   - What we know: With 2 items, directions mode works. With 3+ items, behavior is undocumented.
   - What's unclear: Whether the Maps app opens a proper multi-stop route or just shows pins.
   - Recommendation: Test on simulator during Wave 3 (RouteMapView + export). If multi-stop doesn't chain, use the adaptive fallback (ordered list display for 3+ stops per D-09).

2. **Settings storage for driving threshold (D-03)**
   - What we know: `UserDefaults` is correct for tiny settings per CLAUDE.md.
   - What's unclear: Whether to add a dedicated Settings row this phase or use a hard constant with a TODO.
   - Recommendation: Store in `UserDefaults` via `@AppStorage("plannerDrivingThresholdHours")` with a default of 6.0. Add a Settings row in PLAN-03 task but keep it simple (stepper 2–12h).

3. **EditButton vs. always-on reorder handles**
   - What we know: `.onMove` requires edit mode to surface drag handles.
   - What's unclear: Whether the UI-SPEC's drag handle design implies edit mode or custom always-on handles.
   - Recommendation: Use `EditButton()` in toolbar per standard iOS UX. The UI-SPEC shows `.line.3.horizontal` drag handle icons — these appear in SwiftUI edit mode by default.

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Swift 6.2 | All code | ✓ | 6.2.4 | — |
| Xcode 26.3 | Build + iOS 26 SDK | ✓ | 26.3 (build 17C529) | — |
| iOS 26.2 Simulator SDK | MKMapItem(location:address:), MapPolyline, iOS 26 APIs | ✓ | iOS 26.2 | — |
| MKDirections | Drive-time refinement (D-06) | ✓ (requires network) | iOS 7+ | Haversine estimate (D-07) |
| Apple Maps app | PLAN-05 export target | ✓ (system) | System | Google Maps web URL |
| Google Maps app | PLAN-05 export target (optional) | ✗ (not required) | — | Google Maps web URL (always works) |
| CloudKit (iCloud) | TripPlan sync | ✓ in production | — | Local SwiftData only (per D-04 project rule) |

**Missing dependencies with no fallback:** None — all blocking dependencies are available.
**Missing dependencies with fallback:** Google Maps app (not required; web URL fallback always works).

---

## Validation Architecture

> `workflow.nyquist_validation: true` — section REQUIRED.

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`import Testing`) + XCTest (for SwiftData container helpers) |
| Config | No separate config file — Xcode test target |
| Quick run | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:TripTrackerTests/PlannerTests` |
| Full suite | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16'` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| PLAN-01 | Day-trip generation: radius filter, 4-5 stop cap, nearest-neighbor order | Unit | `xcodebuild test … -only-testing:…/DayTripGenerationTests` | ❌ Wave 0 |
| PLAN-01 | Drive-time estimate: haversine distance/speed calculation | Unit | `xcodebuild test … -only-testing:…/RoutingServiceTests` | ❌ Wave 0 |
| PLAN-02 | Multi-day clustering: k groups, must-include anchoring, day labels | Unit | `xcodebuild test … -only-testing:…/MultiDayClusteringTests` | ❌ Wave 0 |
| PLAN-03 | Feasibility: excessive driving threshold, overpacked, backtracking heuristic | Unit | `xcodebuild test … -only-testing:…/FeasibilityTests` | ❌ Wave 0 |
| PLAN-04 | Stop reorder: sortIndex update after move | Unit | `xcodebuild test … -only-testing:…/ItineraryEditingTests` | ❌ Wave 0 |
| PLAN-05 | Google Maps URL construction: waypoints pipe format, correct parameters | Unit | `xcodebuild test … -only-testing:…/MapExportTests` | ❌ Wave 0 |
| PLAN-05 | Apple Maps openMaps launch (system call) | Manual simulator | — | Manual only |
| PLAN-06 | Mark trip complete: all SavedPlace statuses → .visited | Unit (in-memory SwiftData) | `xcodebuild test … -only-testing:…/TripCompletionTests` | ❌ Wave 0 |
| PLAN-01–06 | SchemaV4 round-trip: save TripPlan + ItineraryItem, fetch, verify sortIndex order | Integration (in-memory container) | `xcodebuild test … -only-testing:…/SchemaV4Tests` | ❌ Wave 0 |
| PLAN-01 | MKDirections leg call (live routing) | Manual / not unit-tested | — | Manual only |

### Pure Logic vs. Network vs. System Calls

| Category | Examples | Test Approach |
|----------|----------|---------------|
| Pure logic (fully unit-testable) | haversine, clustering, feasibility checks, sortIndex update, URL construction, drive-time label formatting, day-label derivation | Swift Testing unit tests — fast, no simulator required |
| SwiftData round-trips | TripPlan/ItineraryItem save+fetch, sortIndex preservation, cascade delete | In-memory ModelContainer tests (existing makeContainer() pattern) |
| Network (cannot unit-test) | `MKDirections.calculate()`, CloudKit sync | Manual; mock via `MockRoutingService` in unit tests |
| System call (cannot unit-test) | `MKMapItem.openMaps()`, `UIApplication.shared.open()` for Google Maps | Manual simulator test |

### Sampling Rate
- **Per task commit:** `xcodebuild test … -only-testing:TripTrackerTests/PlannerTests`
- **Per wave merge:** Full test suite (all existing + new planner tests green)
- **Phase gate:** Full suite green before `/gsd:verify-work`

### Wave 0 Gaps (files to create before implementation)

- [ ] `TripTrackerTests/PlannerTests/DayTripGenerationTests.swift` — RED stubs for PLAN-01 generation logic
- [ ] `TripTrackerTests/PlannerTests/MultiDayClusteringTests.swift` — RED stubs for PLAN-02 clustering
- [ ] `TripTrackerTests/PlannerTests/FeasibilityTests.swift` — RED stubs for PLAN-03 all three checks
- [ ] `TripTrackerTests/PlannerTests/ItineraryEditingTests.swift` — RED stubs for PLAN-04 reorder/sortIndex
- [ ] `TripTrackerTests/PlannerTests/MapExportTests.swift` — RED stubs for PLAN-05 URL construction
- [ ] `TripTrackerTests/PlannerTests/TripCompletionTests.swift` — RED stubs for PLAN-06 status update
- [ ] `TripTrackerTests/PlannerTests/SchemaV4Tests.swift` — RED stubs for SchemaV4 round-trip
- [ ] `TripTrackerTests/Mocks/MockRoutingService.swift` — New mock protocol conformance
- [ ] Update `TripTracker/Services/PlannerEngine.swift` — add `generateMultiDayTrip` to protocol

---

## Security Domain

> `security_enforcement` not set to false — section required.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | No | No new auth flows; SIWA from Phase 1 covers identity |
| V3 Session Management | No | No sessions added |
| V4 Access Control | No | All data is user-owned private CloudKit data |
| V5 Input Validation | Yes | URL construction, stop names, sortIndex values |
| V6 Cryptography | No | No new crypto |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| URL injection via stop names in map export URLs | Tampering | Use `URLComponents` + `URLQueryItem` — automatic percent-encoding; never string concatenation |
| Stop coordinate clamping | Tampering | Guard coordinates to lat[-90,90] / lon[-180,180] before haversine or MKDirections (same pattern as KMZ parser) |
| Excessive MKDirections calls (offline DoS) | Denial of service | Always check `RoutingService.estimatedDriveTime` first; `MKDirections` is network-gated and falls back gracefully (D-07) |
| SwiftData cascade delete data loss | Elevation of privilege | TripPlan.items uses cascade; ItineraryItem references SavedPlace by UUID (not relationship) so trip items are not accidentally deleted when a place is deleted |

---

## Sources

### Primary (HIGH confidence)
- iOS 26.2 SDK headers — `MKDirections.h`, `MKDirectionsResponse.h`, `MKMapItem.h`, `MKDirectionsRequest.h` — verified via direct read and compile tests
- iOS 26.2 SDK compile tests — `CLLocationCoordinate2D` Sendable, `MKDirections` actor usage, `MKMapItem(location:address:)` API — verified via `xcrun swiftc -strict-concurrency=complete`
- `TripTracker/Services/PlannerEngine.swift` — existing protocol shape (read directly)
- `TripTracker/Models/SchemaV3.swift` — existing schema (read directly)
- `TripTracker/Services/NPSDataActor.swift`, `ImportBatchActor.swift` — `@ModelActor` pattern (read directly)
- `TripTracker/App/TripTrackerApp.swift` — ModelContainer setup and schema configuration (read directly)
- `TripTracker/Theme/Theme.swift` — `ThemeColors`, `ThemeSpacing` token names (read directly)
- `.planning/phases/05-trip-planning/05-CONTEXT.md` — all 17 locked decisions (read directly)
- `.planning/phases/05-trip-planning/05-UI-SPEC.md` — screen inventory, interaction contracts, copywriting (read directly)
- `.planning/REQUIREMENTS.md` — PLAN-01..06 requirement text (read directly)
- Google Maps URL documentation — `developers.google.com/maps/documentation/urls/get-started` — waypoints pipe format, 3-stop mobile limit, `api=1` requirement (verified via WebFetch)
- `createwithswift.com/using-mappolyline-overlays-in-mapkit-with-swiftui/` — MapPolyline init with coordinates array, `.stroke()` modifier (verified via WebFetch)

### Secondary (MEDIUM confidence)
- Apple Maps URL parameters (`maps.apple.com/?saddr=&daddr=&dirflg=d`) — confirmed via Apple archived Map Links docs + developer forum DTS engineer comment re iOS 18.4 unified URL update
- `MKMapItem.openMaps(with:launchOptions:)` multi-item behavior — confirmed for 2-item case; 3+ items behavior assumed from community sources
- SwiftData `sortIndex` pattern — confirmed via multiple community sources; CloudKit ordering limitation is well-documented
- SwiftData `@Relationship(deleteRule: .cascade)` CloudKit requirement for optional arrays — confirmed via multiple sources

### Tertiary (LOW confidence / ASSUMED)
- A1–A5 in Assumptions Log above
- 55 km/h haversine fallback speed constant — reasonable but not empirically validated for US trip planning
- Backtracking 80% overhead threshold — sensible but empirically unvalidated

---

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — all frameworks verified in iOS 26.2 SDK; new deprecated APIs identified
- MKDirections API shape: HIGH — verified from header + compile tests
- Architecture patterns: HIGH — follows established project patterns (NPSDataActor, ImportBatchActor, FilterState)
- SchemaV4 migration: HIGH — follows frozen-schema playbook confirmed in project memory
- Map export (Apple Maps multi-stop): MEDIUM — 2-stop confirmed; 3+ behavior assumed
- Clustering algorithm: MEDIUM — standard k-means variant; specific constant tuning assumed
- Feasibility thresholds: LOW — reasonable defaults, empirically unvalidated

**Research date:** 2026-06-18
**Valid until:** 2026-07-18 (30 days — stable Apple frameworks; check iOS 26.3 SDK release notes if available)
