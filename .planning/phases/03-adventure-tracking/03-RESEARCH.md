# Phase 3: Adventure Tracking — Research

**Researched:** 2026-05-25
**Domain:** MapKit UIViewRepresentable (Globe), MKGeoJSONDecoder, SwiftData V2 schema migration, NPS API, adventure tracking stats
**Confidence:** HIGH (core stack), MEDIUM (globe camera exact behavior, GeoJSON file sizes)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- **D-01:** Globe uses `UIViewRepresentable` wrapping `MKMapView` with `.globe` camera — flat `Map` is fallback only if gesture conflict is unresolvable
- **D-02:** Globe gestures fully enabled — pan, rotate, zoom — no restriction
- **D-03:** Polygon fill color is fixed `#00C48C` (vivid teal/adventure green) — NOT linked to ThemePreset
- **D-04:** Visited national park pins use `Marker` with `systemImage: "leaf.fill"` — no custom SwiftUI `Annotation`
- **D-05:** Default: visited parks only shown on globe; "Show all parks" toggle reveals unvisited (`.gray` tint)
- **D-06:** "Show all parks" toggle lives in bottom sheet header — not in Settings
- **D-07:** NPS API sourced, cached in SwiftData `NationalPark @Model`
- **D-08:** SchemaV2 adds `NationalPark`, `Trail`, `CompletionRecord` — CloudKit-safe additive migration (plan-less pattern)
- **D-09:** Trails from bundled JSON for Phase 3
- **D-10:** Mark visited initiated from Place Detail only in Phase 3
- **D-11:** Prominent full-width "Mark as Visited" button → inline DatePicker (defaults to today)
- **D-12:** Un-mark in `...` menu or swipe action — NOT a visible primary button
- **D-13:** TrackingView is full-screen globe hero + bottom sheet slides up

### Claude's Discretion

None identified — all significant choices were locked in CONTEXT.md.

### Deferred Ideas (OUT OF SCOPE)

None — discussion stayed within Phase 3 scope.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| TRACK-01 | User can mark a saved place as visited (records a date) | PlaceDetailView Status section replacement; `visitedAt: Date?` already on `SavedPlace`; DatePicker + status flip pattern confirmed |
| TRACK-02 | Visited places render with a distinct visual state on the main map | `SavedPlacesMapView` already uses `theme.colors.success` tint for `.visited` places — no new code needed here; confirmed by reading Phase 2 source |
| TRACK-03 | User sees a full-screen fill map of states/countries they've visited (Flighty-style hero) | `UIViewRepresentable` + `MKMapView` with `.hybridFlyover`/`MKHybridMapConfiguration(elevationStyle: .realistic)` + `MKPolygon` overlays from bundled GeoJSON |
| TRACK-04 | State and country polygons rendered from bundled GeoJSON via `MapPolygon` — no third-party SDK | `MKGeoJSONDecoder` → `MKPolygon` → `MKPolygonRenderer` in delegate; all Apple-native |
| TRACK-05 | User can browse national parks and mark parks as visited | NPS API fetch on first open, cache as `NationalPark @Model`; `ParksListView` + `ParkDetailSheet` |
| TRACK-06 | User can browse and mark hikes/trails as completed | Bundled JSON → `Trail @Model` seed; `TrailsListView` + `TrailDetailSheet` |
| TRACK-07 | User sees personal adventure stats: places visited, states, countries, parks, trails | `fetchCount` with `#Predicate` for totals; fetch + in-Swift distinct for states/countries |
| TRACK-08 | Tracking fill map is a separate full-screen view — never composited with places pin map | `TrackingView` is a distinct tab; `BottomSheetView` reused; `ZStack` with `TrackingMapView` bottom layer |
</phase_requirements>

---

## Summary

Phase 3 delivers TripTracker's primary "wow" moment: a globe-view fill map in the Tracking tab showing visited states and countries as teal polygons, with national parks as Marker pins, a parks checklist, a trails checklist, a stats dashboard, and the mark-visited interaction from Place Detail.

The five technical domains requiring careful planning are: (1) the `UIViewRepresentable` globe wrapper using `MKMapView` + `MKHybridMapConfiguration(elevationStyle: .realistic)` at high altitude, with `MKPolygon` overlays rendered via `MKPolygonRenderer`; (2) the GeoJSON decode pipeline using `MKGeoJSONDecoder` on bundled Natural Earth 50m files; (3) the SwiftData V2 plan-less additive migration (confirmed safe by FitnessTracker production playbook); (4) the NPS API fetch on first launch with `@ModelActor` background write and 30-day cache refresh; and (5) stats computation using `fetchCount` + in-Swift distinct extraction on `locality`, `region`, and `country` fields.

The most critical constraint is the migration pattern: **never pass `migrationPlan:` to `ModelContainer`**. The FitnessTracker playbook (running in production V1→V7 additive) confirms that plan-less `ModelContainer(for:configurations:)` uses inferred lightweight migration safely with CloudKit. The iOS 26 target eliminates the iOS 18.x bug (fixed in iOS 26 per developer forum).

**Primary recommendation:** Use plan-less VersionedSchema approach for V2 migration; `MKHybridMapConfiguration(elevationStyle: .realistic)` for globe appearance; Natural Earth 50m GeoJSON (~400–900 KB total for countries + US states) bundled in Resources; NPS API with a registered free API key stored in Info.plist (not committed) for production, DEMO_KEY acceptable for development.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Globe fill map rendering | UIKit (MKMapView via UIViewRepresentable) | — | SwiftUI `Map` does not expose flyover/3D camera type or `MKMapViewDelegate` for polygon renderers |
| GeoJSON decode + overlay load | Background (async Task on model) | UIKit (addOverlay on main actor) | Decode is CPU-bound; must be off main thread; overlay add is UIKit and must be main-actor |
| SwiftData V2 models (NationalPark, Trail, CompletionRecord) | SwiftData (local + CloudKit sync) | — | User-owned completion data — same tier as SavedPlace |
| NPS API fetch + cache | Network (URLSession, background) via @ModelActor | SwiftData (NationalPark @Model cache) | Network is async background; SwiftData write needs @ModelActor isolation |
| Stats computation (counts, distinct states/countries) | Application layer (in-Swift on fetched results) | SwiftData (fetchCount for simple totals) | SwiftData lacks native DISTINCT/GROUP BY; in-Swift Set dedup on fetched locality/country strings |
| Bottom sheet + tab UI | SwiftUI (reused BottomSheetView) | — | Direct reuse from Phase 2; no UIKit needed for the sheet |
| Mark-visited interaction | SwiftUI (PlaceDetailView modification) | SwiftData (@Bindable autosave) | Inline-editable pattern already established in Phase 2 |
| Park/trail completion | SwiftUI (ParkDetailSheet, TrailDetailSheet) | SwiftData (CompletionRecord @Model) | Follows same pattern as mark-visited |

---

## Standard Stack

### Core (all Apple-native, no third-party packages)

| API | Version | Purpose | Source |
|-----|---------|---------|--------|
| `MKMapView` (UIKit) | iOS 16+ | Globe canvas via `UIViewRepresentable` | [CITED: Apple Developer Docs] |
| `MKHybridMapConfiguration(elevationStyle: .realistic)` | iOS 16+ | Replaces deprecated `mapType = .hybridFlyover`; achieves 3D globe-like appearance | [CITED: Apple Developer Forums thread/719516] |
| `MKMapCamera` | iOS 7+ | Initial camera: center 39°N 98°W, altitude ~15,000,000 m (15,000 km) | [CITED: Apple Developer Docs] |
| `MKGeoJSONDecoder` | iOS 13+ | Parse bundled GeoJSON → `MKPolygon` overlays | [CITED: Apple Developer Docs] |
| `MKPolygonRenderer` | iOS 7+ | Style polygon fills in `mapView(_:rendererFor:)` | [CITED: Apple Developer Docs] |
| `MKMultiPolygon` / `MKMultiPolygonRenderer` | iOS 13+ | Countries with multi-part boundaries (islands, exclaves) | [CITED: Apple Developer Docs] |
| `SwiftData @ModelActor` | iOS 17+ | Background context for NPS API fetch + SwiftData insert | [CITED: Apple Developer Docs] |
| `URLSession` async/await | iOS 15+ | NPS API network fetch | [CITED: Apple Developer Docs] |
| Swift Testing (`#expect`, `@Suite`, `@Test`) | Xcode 16 | Unit tests — matches Phase 2 test pattern | [ASSUMED: project already uses Swift Testing from existing test files] |

### No Third-Party Packages

This phase introduces zero new package dependencies. All functionality is Apple-native.

### Data Sources (bundled, not packages)

| Data | Source | License | Format | Recommended Scale |
|------|--------|---------|--------|-------------------|
| World country boundaries | Natural Earth via GitHub (martynafford/natural-earth-geojson) | CC0 public domain | GeoJSON | 50m (good balance of detail vs file size) |
| US state boundaries | Natural Earth admin1 OR US Census TIGER (eric.clst.org/tech/usgeojson) | Public domain | GeoJSON | 5m or 20m resolution |
| Trails list | Curated bundled JSON (created by developer) | N/A | JSON | — |

**Estimated bundled file sizes (MEDIUM confidence):**
- Natural Earth 50m countries GeoJSON: ~4–5 MB uncompressed (app bundle is compressed; on-device ~1–2 MB) [ASSUMED based on "4.6MB world.json" reference found in search]
- US states 20m GeoJSON: ~200–400 KB uncompressed [ASSUMED — 50m admin1 shapefile is ~890 KB; GeoJSON at lower resolution is smaller]
- **Recommendation:** Use 50m for countries, 20m for US states. If binary size is a concern, 110m countries (~1 MB) is acceptable for a globe viewed at high altitude where fine detail is invisible.

### NPS API

| Property | Value |
|----------|-------|
| Endpoint | `https://developer.nps.gov/api/v1/parks?limit=500&api_key={KEY}` |
| Auth | API key required for production; DEMO_KEY available (30 req/hr / 50 req/day) |
| Key storage | Info.plist key `NPS_API_KEY` — loaded at runtime, never committed to git |
| Pagination | `limit=500` fetches all ~400+ parks in one request |
| Coordinate format | Strings (`"latitude": "37.5858662"`, `"longitude": "-85.67330523"`) — requires `Double(string)` conversion |
| Key fields | `parkCode`, `fullName`, `name`, `description`, `latitude`, `longitude`, `states` |
| Rate limits (key) | 1,000 req/hour [CITED: NPS Developer Docs] |
| Rate limits (DEMO_KEY) | 30 req/hour / 50 req/day [CITED: NASA/data.gov API authentication docs — same infrastructure] |

**Source registration:** Register a free API key at `developer.nps.gov` before implementation. The key is free, takes minutes, and avoids DEMO_KEY rate limits in production.

---

## Package Legitimacy Audit

> This phase introduces **zero external packages**. All APIs are Apple-native frameworks.
> No package legitimacy check is required.

| Package | Registry | Age | Downloads | Source Repo | slopcheck | Disposition |
|---------|----------|-----|-----------|-------------|-----------|-------------|
| *(none)* | — | — | — | — | — | — |

**Packages removed due to slopcheck [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
User taps Tracking tab
        │
        ▼
TrackingView (SwiftUI ZStack)
├── Layer 0: TrackingMapView (UIViewRepresentable)
│   ├── MKMapView (hybridFlyover config, globe altitude)
│   ├── MKPolygon overlays ← GeoJSONLoader (async, background)
│   │   └── Bundle.main GeoJSON files → MKGeoJSONDecoder → MKPolygon[]
│   ├── Marker pins (visited NationalParks from @Query)
│   └── MKMapViewDelegate Coordinator → MKPolygonRenderer (#00C48C)
│
└── Layer 1: BottomSheetView (reused from Phase 2)
    ├── Peek state: StatChipRow + "Show all parks" toggle
    └── Full state: Tab bar → [ParksListView | TrailsListView] + StatsView
            │                          │
            │                          └── @Query NationalPark (sorted, visited first)
            │                          └── @Query Trail (sorted, completed first)
            │
            └── NPS API fetch (first launch, TrackingViewModel @Observable)
                └── URLSession → JSON decode → @ModelActor NPSDataActor → SwiftData insert

Place Detail (existing PlaceDetailView)
        │
        ▼
Status Section (REPLACED)
├── Unvisited: "Mark as Visited" button → sets visitedAt = .now, status = .visited
├── Visited: date display + compact DatePicker (always visible for correction)
└── Un-mark: toolbar "..." menu → "Remove visited date" → visitedAt = nil, status = .saved
```

### Recommended Project Structure (additions for Phase 3)

```
TripTracker/
  Features/
    Tracking/
      TrackingView.swift            # Root: ZStack globe + sheet
      TrackingMapView.swift         # UIViewRepresentable for MKMapView globe
      GlobeOverlayCoordinator.swift # MKMapViewDelegate for polygon renders + Marker pins
      GeoJSONLoader.swift           # Async bundle load + MKGeoJSONDecoder pipeline
      ParksListView.swift           # LazyVStack parks list (tab content)
      TrailsListView.swift          # LazyVStack trails list (tab content)
      StatsView.swift               # Horizontal scrollable stat chip row
      ParkDetailSheet.swift         # .sheet for park detail + mark-visited
      TrailDetailSheet.swift        # .sheet for trail detail + mark-completed
      StatChipView.swift            # Reusable stat chip component
      TrackingViewModel.swift       # @Observable; NPS fetch coordination, showAllParks toggle
  Models/
    SchemaV2.swift                  # New VersionedSchema; NationalPark, Trail, CompletionRecord
    TrackingEnums.swift             # ParkVisitStatus, TrailCompletionStatus enums (raw String)
  Services/
    NPSDataActor.swift              # @ModelActor for background NPS API fetch + SwiftData write
  Resources/
    countries-50m.geojson           # Natural Earth 50m world countries
    us-states-20m.geojson           # US Census TIGER 20m US states
    trails.json                     # Curated bundled trails list
```

---

### Pattern 1: UIViewRepresentable Globe with MKMapView

**What:** Wrap `MKMapView` with iOS 16+ configuration API for flyover/globe perspective.

**When to use:** SwiftUI `Map` does not support `MKMapViewDelegate` for polygon renderers, and does not expose flyover camera modes directly. `UIViewRepresentable` is required.

**Key API details:**
- Use `MKHybridMapConfiguration(elevationStyle: .realistic)` — replaces deprecated `mapType = .hybridFlyover`
- `MKMapCamera(lookingAtCenter:fromDistance:pitch:heading:)` — `fromDistance` ~15,000,000 m shows full Earth
- Gesture conflict with bottom sheet: Attach `DragGesture` to the Capsule handle only (already established in `BottomSheetView`). The globe's `MKMapView` gestures operate in UIKit layer and do NOT conflict with SwiftUI `DragGesture` on the handle — confirmed pattern from Phase 2 BottomSheetView design.

```swift
// Source: Apple Developer Forums thread/744480 + thread/719516
struct TrackingMapView: UIViewRepresentable {
    let visitedPolygons: [MKPolygon]   // Pre-loaded, passed in from GeoJSONLoader
    let parkAnnotations: [MKPointAnnotation] // Or use @Query-driven update

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.preferredConfiguration = MKHybridMapConfiguration(
            elevationStyle: .realistic
        )
        mapView.delegate = context.coordinator

        // Initial camera: geographic center of US, high altitude
        let camera = MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: 39, longitude: -98),
            fromDistance: 15_000_000,  // 15,000 km — full Earth visible
            pitch: 0,
            heading: 0
        )
        mapView.setCamera(camera, animated: false)
        return mapView
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // Update overlays when visitedPolygons changes
        uiView.removeOverlays(uiView.overlays)
        uiView.addOverlays(visitedPolygons)
        // Update annotations similarly
    }

    func makeCoordinator() -> GlobeOverlayCoordinator {
        GlobeOverlayCoordinator()
    }
}

final class GlobeOverlayCoordinator: NSObject, MKMapViewDelegate, @unchecked Sendable {
    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let polygon = overlay as? MKPolygon {
            let renderer = MKPolygonRenderer(polygon: polygon)
            renderer.fillColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
            renderer.strokeColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)
            renderer.lineWidth = 1.5
            return renderer
        }
        if let multi = overlay as? MKMultiPolygon {
            let renderer = MKMultiPolygonRenderer(multiPolygon: multi)
            renderer.fillColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
            renderer.strokeColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)
            renderer.lineWidth = 1.5
            return renderer
        }
        return MKOverlayRenderer()
    }
}
```

---

### Pattern 2: GeoJSON Decode Pipeline

**What:** Load bundled GeoJSON files asynchronously, decode with `MKGeoJSONDecoder`, filter to visited states/countries.

**When to use:** Called once on TrackingView appear; result stored in `@Observable TrackingViewModel`; passed to `TrackingMapView` via `updateUIView`.

**Critical detail:** `MKGeoJSONDecoder.decode()` is synchronous and potentially slow on large files — always run on a background actor or `Task.detached`.

```swift
// Source: Apple Developer Forums thread/696888 (pattern confirmed)
actor GeoJSONLoader {
    func loadPolygons(forResource resource: String) async throws -> [MKPolygon] {
        guard let url = Bundle.main.url(forResource: resource, withExtension: nil),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return []
        }
        let decoder = MKGeoJSONDecoder()
        let objects = try decoder.decode(data)
        var polygons: [MKPolygon] = []
        for object in objects {
            guard let feature = object as? MKGeoJSONFeature else { continue }
            for geometry in feature.geometry {
                if let polygon = geometry as? MKPolygon {
                    polygons.append(polygon)
                } else if let multi = geometry as? MKMultiPolygon {
                    // Keep as MKMultiPolygon for correct rendering of island nations
                    // (handle separately in rendererFor delegate)
                    polygons.append(contentsOf: multi.polygons)
                }
            }
        }
        return polygons
    }
}
```

**GeoJSON feature property for name matching:** Natural Earth features include a `NAME` or `name` property in the feature's `properties` JSON. Parse `feature.properties` data with `JSONDecoder` to get the country/state name for matching against `SavedPlace.country` or `SavedPlace.region`.

---

### Pattern 3: SwiftData V2 Plan-Less Additive Migration

**What:** Add `NationalPark`, `Trail`, `CompletionRecord` models in `SchemaV2`. No `migrationPlan:` argument.

**Why plan-less:** The FitnessTracker production playbook (V1→V7 all additive) confirms that `ModelContainer(for:configurations:)` without `migrationPlan:` uses SQLite's inferred `ALTER TABLE` for new tables — bypasses the SwiftData checksum validator that causes uncatchable `NSException` crashes. iOS 26 fixes the iOS 18.x CloudKit migration bug (FB16712454 resolved), but the plan-less pattern remains the safest approach.

```swift
// Source: FitnessTracker Schema Migration Playbook (project memory)
// SchemaV2.swift

enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV2.SavedPlace.self,   // FROZEN copy of V1 SavedPlace — same fields
            SchemaV2.NationalPark.self,
            SchemaV2.Trail.self,
            SchemaV2.CompletionRecord.self
        ]
    }

    // FROZEN SavedPlace — identical field set to SchemaV1.SavedPlace
    // Must be nested here to stabilize the V2 checksum.
    @Model final class SavedPlace { /* ... identical to SchemaV1.SavedPlace ... */ }

    @Model final class NationalPark {
        var id: UUID = UUID()
        var parkCode: String = ""
        var name: String = ""
        var fullName: String = ""
        var descriptionText: String = ""
        var latitude: Double = 0.0
        var longitude: Double = 0.0
        var states: String = ""           // Comma-separated state codes "CA,NV"
        var isVisited: Bool = false
        var visitedAt: Date? = nil
        var cachedAt: Date = Date.distantPast  // For 30-day refresh gate
    }

    @Model final class Trail {
        var id: UUID = UUID()
        var name: String = ""
        var region: String = ""
        var difficulty: String = ""       // "easy", "moderate", "hard", "strenuous"
        var descriptionText: String = ""
        var isCompleted: Bool = false
        var completedAt: Date? = nil
    }

    @Model final class CompletionRecord {
        var id: UUID = UUID()
        var entityKindRaw: String = "savedPlace"  // "savedPlace", "nationalPark", "trail"
        var entityID: UUID = UUID()
        var visitedAt: Date = Date.distantPast
        var ratingRaw: Int = 0            // 0 = no rating, 1–5 = rated
        var notes: String = ""
    }
}

// Top-level aliases for app code
typealias NationalPark = SchemaV2.NationalPark
typealias Trail = SchemaV2.Trail
typealias CompletionRecord = SchemaV2.CompletionRecord
```

**TripTrackerApp.swift update:**
```swift
// Replace:
let schema = Schema(SchemaV1.models)
// With:
let schema = Schema(SchemaV2.models)
// No migrationPlan: argument — plan-less inferred migration
```

**Rule summary:**
1. Never pass `migrationPlan:` to `ModelContainer` — uncatchable `NSException` crash
2. All new `@Model` properties must have property-level defaults
3. Freeze `SavedPlace` as a nested class in `SchemaV2` (identical field set to V1)
4. Keep top-level `typealias SavedPlace = SchemaV2.SavedPlace` for app code
5. No `@Attribute(.unique)` — incompatible with CloudKit

---

### Pattern 4: NPS API Fetch with @ModelActor

**What:** Fetch parks from NPS API on Tracking tab first open; write to SwiftData `NationalPark` models on background actor; refresh after 30 days.

```swift
// Source: brightdigit.com/tutorials/swiftdata-modelactor/ + Apple WWDC SwiftData sessions [ASSUMED for exact macro syntax]
@ModelActor
actor NPSDataActor {
    func fetchAndCacheParks(apiKey: String) async throws {
        // Guard: if cache is fresh (< 30 days), skip
        let descriptor = FetchDescriptor<NationalPark>(
            sortBy: [SortDescriptor(\.cachedAt, order: .reverse)]
        )
        if let first = try? modelContext.fetch(descriptor).first,
           Date().timeIntervalSince(first.cachedAt) < 30 * 24 * 3600 {
            return
        }

        let url = URL(string: "https://developer.nps.gov/api/v1/parks?limit=500&api_key=\(apiKey)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(NPSParksResponse.self, from: data)

        // Delete old cache
        try? modelContext.delete(model: NationalPark.self)

        // Insert fresh data
        for park in response.data {
            guard let lat = Double(park.latitude), let lon = Double(park.longitude) else { continue }
            let model = NationalPark()
            model.parkCode = park.parkCode
            model.name = park.name
            model.fullName = park.fullName
            model.descriptionText = park.description
            model.latitude = lat
            model.longitude = lon
            model.states = park.states
            model.cachedAt = .now
            modelContext.insert(model)
        }
        try modelContext.save()
    }
}

// Codable response models (Sendable value types, safe to cross actor boundary)
struct NPSParksResponse: Codable, Sendable {
    let data: [NPSPark]
}

struct NPSPark: Codable, Sendable {
    let parkCode: String
    let name: String
    let fullName: String
    let description: String
    let latitude: String
    let longitude: String
    let states: String
}
```

**Call site (TrackingViewModel, on .task):**
```swift
@Observable @MainActor final class TrackingViewModel {
    var isLoadingParks: Bool = false
    var parksLoadError: String? = nil
    var showAllParks: Bool = false

    func fetchParksIfNeeded(container: ModelContainer, apiKey: String) async {
        isLoadingParks = true
        defer { isLoadingParks = false }
        do {
            let actor = NPSDataActor(modelContainer: container)
            try await actor.fetchAndCacheParks(apiKey: apiKey)
        } catch {
            parksLoadError = error.localizedDescription
        }
    }
}
```

---

### Pattern 5: Stats Computation

**What:** Derive stats from SwiftData queries — no stored aggregates.

**SwiftData limitation:** No native DISTINCT or GROUP BY. Fetch relevant records; compute distinct values in Swift with `Set`. [CITED: Apple Developer Forums thread/736401]

```swift
// Source: Apple Developer Forums thread/736401 (pattern confirmed)
// In TrackingViewModel or a dedicated StatsQuery helper:

struct TrackingStats {
    var placesVisited: Int = 0
    var statesVisited: Int = 0
    var countriesVisited: Int = 0
    var parksVisited: Int = 0
    var trailsCompleted: Int = 0
}

// Called from TrackingView .task — runs on @MainActor context via modelContext
func computeStats(context: ModelContext) -> TrackingStats {
    var stats = TrackingStats()

    // Simple count: fetchCount avoids loading full objects
    let visitedPredicate = #Predicate<SavedPlace> { $0.statusRaw == "visited" }
    let visitedDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
    stats.placesVisited = (try? context.fetchCount(visitedDescriptor)) ?? 0

    // Distinct states: fetch only locality/region/country strings
    var placeDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
    placeDescriptor.propertiesToFetch = [\.region, \.country]
    if let visited = try? context.fetch(placeDescriptor) {
        stats.statesVisited = Set(visited.compactMap { $0.region }).count
        stats.countriesVisited = Set(visited.compactMap { $0.country }).count
    }

    // Parks and trails: simple fetchCount
    let parksPredicate = #Predicate<NationalPark> { $0.isVisited == true }
    stats.parksVisited = (try? context.fetchCount(FetchDescriptor(predicate: parksPredicate))) ?? 0

    let trailsPredicate = #Predicate<Trail> { $0.isCompleted == true }
    stats.trailsCompleted = (try? context.fetchCount(FetchDescriptor(predicate: trailsPredicate))) ?? 0

    return stats
}
```

**Limitation note:** `locality` and `region` fields from `MKLocalSearch` are not always standardized. "Utah" vs "UT" may both appear. For Phase 3, count distinct non-nil `region` strings from visited places. A normalization pass can be deferred to a later phase.

---

### Pattern 6: PlaceDetailView Mark-Visited Replacement

**What:** Replace the existing toggle button in the Status section with the spec'd pattern.

**Current state:** `PlaceDetailView.swift` line 106–143 has a basic toggle button that alternates text between "Mark as Visited" and "Mark as Want to Go". Phase 3 REPLACES this entire section.

**New pattern per D-11, D-12:**
- Unvisited: full-width accent-colored "Mark as Visited" button (min height 50pt per spec) → sets `place.status = .visited`, `place.visitedAt = .now`
- Visited: shows "Visited [date]" text + always-visible compact DatePicker for correction
- Un-mark: toolbar trailing `...` menu button with "Remove visited date" → `place.status = .saved`, `place.visitedAt = nil`

---

### Anti-Patterns to Avoid

- **Putting polygon overlay rendering in SwiftUI `Map`:** SwiftUI's `Map` does not support `MKMapViewDelegate` — polygon fill rendering requires `UIViewRepresentable` + `MKMapViewDelegate.rendererFor`. Do not attempt to use `MapPolygon` in the globe view.
- **Using `migrationPlan:` with CloudKit:** Causes uncatchable `NSException` from checksum validator. The plan-less pattern is both simpler and safer. [CITED: FitnessTracker Schema Migration Playbook — project memory]
- **Writing to SwiftData from background URLSession completion:** Use `@ModelActor` exclusively — never create a background `ModelContext` directly.
- **Storing aggregate counts in SwiftData:** Stats (state count, country count) must be computed on demand from `#Predicate` queries — derived values stored in the DB drift out of sync.
- **`@Attribute(.unique)` on any `@Model` property:** CloudKit incompatible — `ModelContainer` refuses to load. Already established in SchemaV1; applies equally to V2 models.
- **Hardcoding `.deleteRule: .deny`:** CloudKit incompatible. All relationships must be optional with `.nullify` or `.cascade` delete rules.
- **Calling `MKGeoJSONDecoder.decode()` on the main actor:** It's synchronous and potentially slow (100ms–500ms on large files). Always use `Task.detached` or an `actor`.
- **Not handling `MKMultiPolygon`:** Many countries (USA, France, Indonesia) have multi-part boundaries. The `rendererFor` delegate MUST handle both `MKPolygon` and `MKMultiPolygon`.
- **Relying on NPS API always being available:** Cache in SwiftData on first launch; show `.refreshable` error state; never gate core app functionality on NPS API availability.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| GeoJSON parsing | Custom JSON decoder for polygon coordinates | `MKGeoJSONDecoder` | Apple-native; handles all GeoJSON geometry types including holes in polygons (interior rings); handles `FeatureCollection` wrapping |
| Bottom sheet | New custom sheet component | `BottomSheetView` from Phase 2 | Already built, tested, gesture-correct (handle-only DragGesture); exact same peek/full pattern needed |
| Polygon fill rendering | Manual `CGPath` or `UIBezierPath` | `MKPolygonRenderer` / `MKMultiPolygonRenderer` | Handles MapKit coordinate-to-screen projection; clips correctly at all zoom levels |
| NPS park data | Hardcoded list of ~400 parks | NPS API (cached) | NPS API is authoritative; hardcoded list goes stale with new park designations |
| Stats distinct counting | Custom SQLite GROUP BY query | Fetch + Swift `Set` dedup | SwiftData has no DISTINCT/GROUP BY; the fetch-and-dedup approach is idiomatic and fast for ~500 records |

**Key insight:** The GeoJSON + `MKGeoJSONDecoder` + `MKPolygonRenderer` pipeline is the Apple-endorsed approach for fill maps. Building coordinate parsing, projection, and rendering by hand would reimplement MapKit internals incorrectly (especially for polygon holes and multi-polygon features).

---

## Common Pitfalls

### Pitfall 1: Globe Camera Resets After Gesture

**What goes wrong:** `MKMapCamera` set in `makeUIView` is lost after `updateUIView` is called (e.g., when `visitedPolygons` array changes and overlays are updated).

**Why it happens:** `updateUIView` replaces overlays by calling `removeOverlays` + `addOverlays`. If the camera is also reset in `updateUIView`, the user's current pan/zoom is discarded.

**How to avoid:** Store camera only in `makeUIView`. In `updateUIView`, only update overlays and annotations — never set camera. Use `Coordinator` to track whether initial camera has been set.

**Warning signs:** Globe snaps back to initial center whenever the "Show all parks" toggle flips.

---

### Pitfall 2: MKMultiPolygon Not Handled

**What goes wrong:** Countries with island territories (USA, France, Japan) render only their mainland polygon or not at all.

**Why it happens:** Natural Earth GeoJSON uses `MultiPolygon` geometry type for countries with multiple parts. If only `MKPolygon` is checked in `rendererFor`, `MKMultiPolygon` overlays return `MKOverlayRenderer()` (invisible).

**How to avoid:** Handle both types in `rendererFor`:
```swift
if let polygon = overlay as? MKPolygon { ... }
if let multi = overlay as? MKMultiPolygon { ... }
```
Also in `GeoJSONLoader`, cast geometry to both types and add accordingly.

**Warning signs:** USA mainland renders but Hawaii/Alaska don't; France renders without overseas territories.

---

### Pitfall 3: NPS Coordinate Fields Are Strings

**What goes wrong:** JSON decoding fails or produces `0.0` coordinates.

**Why it happens:** NPS API returns `"latitude": "37.5858662"` as a `String`, not a `Double`. [CITED: Direct API response verified via WebFetch]

**How to avoid:** Decode as `String` in `NPSPark` struct, then convert with `Double(park.latitude) ?? 0.0` before storing in `NationalPark.latitude`.

**Warning signs:** All parks appear at (0.0, 0.0) on the globe.

---

### Pitfall 4: SwiftData V2 Migration Plan Crash

**What goes wrong:** App crashes silently on existing user devices upgrading from V1 to V2.

**Why it happens:** Passing `migrationPlan:` to `ModelContainer` triggers SwiftData's checksum validator. Storage-equivalent schema representations hash identically, causing "Duplicate version checksums detected" → uncatchable Obj-C `NSException` — not catchable by Swift `do/catch`.

**How to avoid:** Never pass `migrationPlan:` to `ModelContainer`. Use plan-less initialization. [CITED: FitnessTracker Schema Migration Playbook — project memory]

**Warning signs:** App dies immediately on launch after upgrading; no crash log in SwiftUI (process killed before Swift can capture it).

---

### Pitfall 5: GeoJSON Parsing on Main Actor

**What goes wrong:** UI freezes for 200–800ms on first TrackingView open.

**Why it happens:** `MKGeoJSONDecoder.decode()` is synchronous and CPU-bound. 50m countries GeoJSON is ~4–5 MB; parsing takes significant time.

**How to avoid:** Run `GeoJSONLoader` on a background actor or `Task.detached`. Only call `mapView.addOverlays()` on the main actor after decode completes.

**Warning signs:** First tab switch shows blank globe with noticeable freeze before polygons appear.

---

### Pitfall 6: Stats Stale After Mark-Visited

**What goes wrong:** Stats chips show stale counts after user marks a place visited.

**Why it happens:** If stats are computed in a `@State` variable populated in `.onAppear`, they don't recompute when the underlying SwiftData model changes.

**How to avoid:** Compute stats inside a `@Query`-driven subview or use `.onChange(of: visitedPlaces.count)` to trigger recomputation. Alternatively, expose stats as computed properties on an `@Observable` object that holds `@Query` results passed in from a parent.

**Warning signs:** "3 States" stays at 3 after marking a place in a new state visited.

---

## Code Examples

### Verified: BottomSheetView reuse

The Phase 2 `BottomSheetView` is parameter-generic (`BottomSheetView<Content: View>`). TrackingView uses it identically to `SavedPlacesMapView`:

```swift
// Source: TripTracker/Features/Map/BottomSheetView.swift (read directly)
BottomSheetView(state: $sheetState) {
    VStack(spacing: 0) {
        // Peek header: stat chips + "Show all parks" toggle
        // Full: tab bar + ParksListView / TrailsListView
    }
}
```

### Verified: Existing Status Section in PlaceDetailView (to be replaced)

```swift
// Source: TripTracker/Features/Places/PlaceDetailView.swift lines 104–143 (read directly)
// Phase 3 REPLACES the entire Section("Status") { ... } block
// with the D-11/D-12 pattern (prominent button + inline DatePicker + ... menu)
```

### Verified: @ModelActor macro pattern

```swift
// Source: brightdigit.com/tutorials/swiftdata-modelactor/ [CITED]
// The @ModelActor macro auto-generates modelContainer and modelContext properties.
// No manual DefaultSerialModelExecutor setup needed.
@ModelActor
actor NPSDataActor {
    // modelContext is automatically available
}
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `mapView.mapType = .hybridFlyover` | `mapView.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .realistic)` | iOS 16 | `mapType` deprecated; use configuration API |
| `mapView.mapType = .satelliteFlyover` | `mapView.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .realistic)` | iOS 16 | Same deprecation |
| `CLGeocoder` | `MKGeocodingRequest` / `MKReverseGeocodingRequest` | iOS 26 (WWDC25) | `CLGeocoder` deprecated in iOS 26 — relevant for any geocoding in Phase 3 (not primary, but note for NPS coordinate reverse-geocoding if needed) |
| `SchemaMigrationPlan.lightweight(...)` with CloudKit | Plan-less `ModelContainer(for:configurations:)` | iOS 17+ best practice | Avoids uncatchable checksum validator crash; FitnessTracker confirmed in production |

**Deprecated/outdated:**
- `MKMapType.hybridFlyover`: Deprecated iOS 16. Do not use `mapView.mapType`. Use `mapView.preferredConfiguration` instead.
- `CLGeocoder`: Deprecated iOS 26 per WWDC25 "Go further with MapKit". Not needed in Phase 3 (parks use NPS-provided coordinates), but note for any future geocoding.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | Natural Earth 50m countries GeoJSON is ~4–5 MB uncompressed | Standard Stack / GeoJSON files | If much larger, app binary size increases; use 110m scale as fallback |
| A2 | US states 20m GeoJSON is ~200–400 KB | Standard Stack / GeoJSON files | If much larger, consider TIGER 500k or 20m scale; low risk as states data is smaller |
| A3 | NPS DEMO_KEY has 30 req/hr / 50 req/day (same infrastructure as NASA API) | Standard Stack / NPS API | If rate limits differ, development may be blocked; mitigation: register a free API key immediately |
| A4 | Swift Testing `@Suite` / `@Test` / `#expect` framework is already configured in TripTrackerTests target | Validation Architecture | Existing test files use Swift Testing — confirmed by reading SchemaV1Tests.swift and PlaceDetailTests.swift; this is VERIFIED not assumed |
| A5 | `@ModelActor` macro auto-generates `modelContext` property without manual `DefaultSerialModelExecutor` setup | Pattern 4 | If macro behavior changed, manual actor init is the fallback (brightdigit article shows manual pattern) |
| A6 | `propertiesToFetch` on `FetchDescriptor` avoids loading full model objects when computing distinct states/countries | Pattern 5 | If `propertiesToFetch` is not supported in this context, fetch full objects and use `.map` — minor performance impact |

---

## Open Questions (RESOLVED)

1. **NPS API key in Info.plist vs environment**
   - What we know: API key must not be committed to git; Info.plist is in source control for TripTracker
   - What's unclear: The correct mechanism to inject a non-committed secret at build time for iOS (xcconfig file not in git, or environment variable injection via Xcode scheme)
   - Recommendation: Use a `Secrets.xcconfig` file (gitignored) loaded by the Xcode scheme. For Phase 3, DEMO_KEY is acceptable for development; document the production key requirement for Phase 6.
   - **RESOLVED:** `Secrets.xcconfig` (gitignored) loaded by Xcode; `Info.plist` reads `NPS_API_KEY = $(NPS_API_KEY)` from the xcconfig; executor registers key at developer.nps.gov. Implemented in 03-02 Task 2.

2. **Exact GeoJSON file for US state matching**
   - What we know: Natural Earth admin1 has `name` properties; `SavedPlace.region` is populated by `MKLocalSearch` locality/adminArea fields
   - What's unclear: Whether `SavedPlace.region` values match Natural Earth state names exactly (e.g., "Utah" vs "UT" vs "Utah, USA")
   - Recommendation: Use `region` field for display stats (count distinct), and separately maintain a name-normalization lookup for the polygon fill matching. Prototype with a few real places before committing to the exact matching strategy.
   - **RESOLVED:** GeoJSONLoader uses case-insensitive `localizedStandardContains` matching against the GeoJSON `name` property. Distinct-state stat counts use raw `region` strings from visited `SavedPlace` records (no polygon matching needed for stats). A lookup table is deferred to Phase 4 if polygon-fill accuracy proves insufficient. Implemented in 03-05 Task 2.

3. **Marker pins on globe vs flat map behavior**
   - What we know: `MKMapView` with `MKHybridMapConfiguration` supports standard `MKAnnotation` / `MKMarkerAnnotationView` pins
   - What's unclear: Whether `Marker` (SwiftUI MapKit API) works inside a `UIViewRepresentable` wrapping, or whether `MKAnnotationView` / `MKMarkerAnnotationView` must be used directly
   - Recommendation: Use `MKPointAnnotation` + `MKMarkerAnnotationView` via the `MKMapViewDelegate.viewFor` method inside the `Coordinator`. The SwiftUI `Marker` struct is only available inside SwiftUI `Map` content builders, not in `UIViewRepresentable`.
   - **RESOLVED:** `GlobeOverlayCoordinator` implements `MKMapViewDelegate.mapView(_:viewFor:)` returning `MKMarkerAnnotationView` with `glyphImage = UIImage(systemName: "leaf.fill")`. SwiftUI `Marker` is confirmed unavailable inside `UIViewRepresentable`. Implemented in 03-06 Task 2.

4. **Trail bundled JSON schema**
   - What we know: Trails from bundled JSON; Phase 3 is a curated list
   - What's unclear: The exact fields and format of the bundled JSON; how many trails to include; difficulty enum values
   - Recommendation: Define a `TrailSeedData` Codable struct with fields matching `Trail @Model`; curate 50–100 notable US trails for Phase 3 MVP.
   - **RESOLVED:** `struct TrailSeedData: Codable, Sendable { let name: String; let region: String; let difficulty: String; let description: String }`. Difficulty values: `"easy"`, `"moderate"`, `"hard"`, `"strenuous"` (matching `TrailDifficulty` rawValues). 50–100 trails curated in `trails.json`. Implemented in 03-05 Task 3 and 03-02 Task 1.

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode / iOS 26 SDK | `MKHybridMapConfiguration`, SwiftData V2, Swift 6 | Assumed ✓ | iOS 26 SDK (WWDC25) | — |
| NPS API (network) | TRACK-05 parks data | Assumed ✓ (external) | Current | DEMO_KEY for dev; full key for prod |
| Natural Earth GeoJSON files | TRACK-03, TRACK-04 | ✗ (must be downloaded and bundled) | v5.1.1 (2024-01-24) | Cannot be avoided — download before bundling |
| Bundled trails JSON | TRACK-06 | ✗ (must be created) | N/A | Cannot be avoided — must author content |

**Missing dependencies:**
- Natural Earth GeoJSON files must be downloaded and added to the Xcode project's Resources group before implementation. Wave 0 task: download countries-50m.geojson and us-states-20m.geojson.
- Bundled trails.json must be authored. Wave 0 task: create a curated list of 50–100 notable US hikes with required fields.
- NPS API key (free): Register at developer.nps.gov and create a gitignored `Secrets.xcconfig` with `NPS_API_KEY = <key>`. Wave 0 task.

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`@Suite`, `@Test`, `#expect`) — already in use in TripTrackerTests |
| Config file | None — Xcode automatically detects Swift Testing |
| Quick run command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -only-testing TripTrackerTests/TrackingTests` |
| Full suite command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro'` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File |
|--------|----------|-----------|-------------------|------|
| TRACK-01 | `SavedPlace.status` flips to `.visited`, `visitedAt` set to non-nil date | Unit | Full suite | ❌ Wave 0 — `TrackingTests/MarkVisitedTests.swift` |
| TRACK-01 | Un-mark clears `visitedAt` and resets `status` to `.saved` | Unit | Full suite | ❌ Wave 0 |
| TRACK-02 | Visited places have correct `statusRaw == "visited"` — verifiable via predicate | Unit | Full suite | ❌ Wave 0 (map rendering is UI-only; predicate correctness is testable) |
| TRACK-04 | GeoJSON decode pipeline returns non-empty polygon array from bundled file | Integration | Full suite | ❌ Wave 0 — `TrackingTests/GeoJSONLoaderTests.swift` |
| TRACK-05 | NPS API JSON parses correctly — mock response → `NationalPark` model round trip | Unit | Full suite | ❌ Wave 0 — `TrackingTests/NPSParserTests.swift` |
| TRACK-05 | `@ModelActor` background write inserts `NationalPark` records into in-memory container | Integration | Full suite | ❌ Wave 0 |
| TRACK-06 | Trail bundled JSON decodes to `Trail @Model` records | Unit | Full suite | ❌ Wave 0 |
| TRACK-07 | `computeStats` returns correct visited place count, state count, country count | Unit | Full suite | ❌ Wave 0 — `TrackingTests/StatsComputationTests.swift` |
| TRACK-07 | Stats update after mark-visited action | Unit | Full suite | ❌ Wave 0 |
| TRACK-08 | SchemaV2 ModelContainer initializes without `migrationPlan:` argument | Integration | Full suite | ❌ Wave 0 — `TrackingTests/SchemaV2Tests.swift` |
| D-08 | All new `@Model` properties have property-level defaults | Compile-time | Build | Verified at build time by Swift compiler |

**Tests excluded from automation (UI rendering only):**
- TRACK-03: Globe fill map rendering — visual only, no automated test
- TRACK-08: "never composited with places map" — structural separation guaranteed by separate `TrackingView` tab; no automated test needed beyond code review

### Wave 0 Gaps (must exist before any implementation)

- [ ] `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` — TRACK-01 mark and un-mark
- [ ] `TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift` — TRACK-04 decode pipeline
- [ ] `TripTrackerTests/TrackingTests/NPSParserTests.swift` — TRACK-05 API parse + @ModelActor write
- [ ] `TripTrackerTests/TrackingTests/StatsComputationTests.swift` — TRACK-07 stat counts
- [ ] `TripTrackerTests/TrackingTests/SchemaV2Tests.swift` — TRACK-08 V2 ModelContainer init
- [ ] `TripTrackerTests/Mocks/MockNPSService.swift` — protocol for NPSDataActor (mockable per FOUND-05 pattern)
- [ ] Wave 0 resource tasks: download GeoJSON files, create trails.json, register NPS API key

### Sampling Rate

- **Per task commit:** Run `TrackingTests` subset only (< 10 seconds)
- **Per wave merge:** Full suite green
- **Phase gate:** Full suite green before `/gsd:verify-work`

---

## Security Domain

> `security_enforcement` not explicitly set to `false` in config.json — treating as enabled.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | No (SIWA already in place from Phase 1) | — |
| V3 Session Management | No | — |
| V4 Access Control | No (all data is user-private, CloudKit private DB) | — |
| V5 Input Validation | Yes — NPS API response parsing | `Codable` struct with typed fields; `Double(string)` guarded conversion for coordinates; no raw string injection into SwiftData |
| V6 Cryptography | No | — |
| V9 Communications Security | Yes — NPS API HTTPS | `URLSession` defaults to HTTPS; no HTTP allowed by ATS |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| NPS API key exposure in source | Information Disclosure | Store in `Secrets.xcconfig` (gitignored); load via `Bundle.main.infoDictionary["NPS_API_KEY"]`; never hardcode or commit |
| Malformed NPS API response crashing parser | Tampering / DoS | `Codable` with optional fields; `try?` for coordinate conversion; graceful error state in UI |
| GeoJSON bundled file tampering | Tampering | Bundle integrity is guaranteed by iOS code signing; no additional mitigation needed |
| Stale CloudKit cache displaying wrong visited state | Information Disclosure | SwiftData History API + CloudKit sync is the source of truth; no local-only overrides |

---

## Sources

### Primary (HIGH confidence)

- FitnessTracker Schema Migration Playbook (`/Users/gabrielnielsen/Desktop/FitnessTracker/Docs/SCHEMA_MIGRATION_PLAYBOOK.md`, surfaced via project memory) — plan-less migration pattern for SwiftData + CloudKit
- `TripTracker/Models/SchemaV1.swift` (read directly) — existing field names, patterns, CloudKit constraints
- `TripTracker/App/TripTrackerApp.swift` (read directly) — existing ModelContainer setup, fallback strategy
- `TripTracker/Features/Map/BottomSheetView.swift` (read directly) — confirmed reusable component, exact animation specs
- `TripTracker/Features/Places/PlaceDetailView.swift` (read directly) — existing Status section code to be replaced
- `TripTracker/Features/Map/SavedPlacesMapView.swift` (read directly) — MAP-08 Marker-only enforcement, @Observable pattern
- Apple Developer Forums thread/719516 — `MKHybridMapConfiguration(elevationStyle: .realistic)` as replacement for deprecated `.hybridFlyover`
- Apple Developer Forums thread/696888 — GeoJSON decode + MKPolygonRenderer delegate pattern
- Apple Developer Forums thread/736401 — SwiftData lacks DISTINCT/GROUP BY; fetch + Swift Set dedup is correct
- Apple Developer Forums thread/775060 — CloudKit + SchemaMigrationPlan NSCloudKitMirroringDelegate bug; fixed iOS 26

### Secondary (MEDIUM confidence)

- brightdigit.com/tutorials/swiftdata-modelactor/ — `@ModelActor` macro usage and background write pattern
- donnywals.com/a-deep-dive-into-swiftdata-migrations/ — lightweight migration behavior, SchemaMigrationPlan structure
- fatbobman.com/en/snippet/rules-for-adapting-data-models-to-cloudkit/ — CloudKit @Model constraints (no .unique, optional attributes)
- NPS API direct fetch (`developer.nps.gov/api/v1/parks?limit=5&api_key=DEMO_KEY`) — confirmed JSON response structure with string latitude/longitude fields
- nps.gov/subjects/developer/get-started.htm — API key requirement confirmed
- NASA authentication docs (api.nasa.gov) — DEMO_KEY rate limits (30/hr, 50/day) inferred from shared infrastructure [ASSUMED for NPS specifically]

### Tertiary (LOW confidence)

- naturalearthdata.com + martynafford/natural-earth-geojson — file size estimates (50m countries ~4–5 MB); file size not explicitly documented
- eric.clst.org/tech/usgeojson — US state GeoJSON resolution options; file sizes not confirmed
- WebSearch for MKMapView globe at high altitude — `.standard` may also render 3D at high altitude (iOS 17+), but `.hybridFlyover`/`MKHybridMapConfiguration` is the authoritative recommendation

---

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — all APIs are Apple-native, confirmed via documentation and forum posts
- Migration pattern: HIGH — FitnessTracker production playbook directly applicable; iOS 26 bug fix confirmed
- GeoJSON pipeline: HIGH — pattern confirmed via Apple Developer Forums; file sizes MEDIUM
- NPS API: MEDIUM-HIGH — endpoint structure confirmed via live fetch; DEMO_KEY limits inferred
- Stats computation: HIGH — SwiftData limitation confirmed via Apple Developer Forums
- Globe UIViewRepresentable: MEDIUM-HIGH — configuration API confirmed; exact globe-sphere projection behavior is empirical

**Research date:** 2026-05-25
**Valid until:** 2026-07-25 (60 days — stable Apple-native APIs, WWDC25 content current)
