# Architecture Patterns: TripTracker (iOS)

**Domain:** Geographic saved-places / adventure tracking / trip planner
**Researched:** 2026-05-23
**Confidence:** HIGH (primary sources: WWDC 2023/2024/2025 sessions, Apple developer documentation, existing codebase inspection; specific session links cited per claim)

---

## Status: What Exists at Phase 0

The following is already shipped and locked:

- `TripTrackerApp` — `ModelContainer(for: SavedPlace.self)` with `.modelContainer` scene modifier
- `RootView` — 5-tab TabView (Home / Places / Map / Planner / Settings); `ThemeManager` injected via `@Environment`
- `SavedPlace` — `@Model` with UUID, coordinates, address fields, sourceURL, enums stored as raw strings
- `PlaceEnums` — `PlaceType`, `PlaceSourceKind`, `PlacePriority`, `PlaceStatus` — `Sendable`, `Codable`, raw-string backed for CloudKit safety
- `Theme/` — local theme stack complete (`Theme`, `ThemePreset`, `ThemeManager`, `ThemeMode`, `ThemePicker`, `ColorHex`)
- Entitlements — CloudKit + Sign in with Apple wired

---

## Recommended Architecture

### Layer Map

```
┌─────────────────────────────────────────────────────────┐
│  Features/  (SwiftUI views + feature-scoped ViewModels) │
│  Capture · Places · Map · Planner · Tracking · Settings  │
├─────────────────────────────────────────────────────────┤
│  Core/  (app-wide environment objects, auth, errors)    │
├──────────────────────┬──────────────────────────────────┤
│  Services/  (async,  │  Models/  (SwiftData @Models,    │
│  protocol-backed,    │  enums, domain value types,       │
│  mockable)           │  no UIKit/SwiftUI imports)        │
├──────────────────────┴──────────────────────────────────┤
│  SwiftData + CloudKit private database (sync layer)     │
└─────────────────────────────────────────────────────────┘
```

Data flows **down** into services and models. Views never import CloudKit directly. Services never import SwiftUI.

---

## Component Boundaries

| Component | Responsibility | Allowed Imports | Talks To |
|-----------|---------------|-----------------|----------|
| `App/` | App entry point, scene wiring, ModelContainer setup | SwiftUI, SwiftData | Core, Features |
| `Core/` | AuthManager, AppEnvironment, error types, analytics events | Foundation, SwiftUI | Services, Models |
| `Models/` | SwiftData `@Model` classes, enums, export/import Codable types | Foundation, SwiftData | Nothing |
| `Services/` | PlaceLookupService, ImportService, GeocodingService, PlannerEngine, FeasibilityEngine | Foundation, CoreLocation, MapKit (data only) | Models |
| `Features/*/` | SwiftUI views, `@Observable` feature ViewModels | SwiftUI, MapKit (display) | Core, Services, Models |
| `Theme/` | ThemeManager, ThemePreset, Theme struct, ThemePicker | SwiftUI | Nothing (injected) |

**Rule:** No feature imports another feature. Shared logic gets promoted to Services or Core only when it has two actual consumers — not speculatively.

---

## Data Model Structure

### Entity Boundaries and Relationships

```
SavedPlace ─────────┐
  id: UUID           │  @Relationship(deleteRule: .cascade, inverse: \CompletionRecord.place)
  name, coords, ...  ├──► [CompletionRecord]
  type, priority,    │
  status             └──► [ItineraryItem] (via savedPlaceID — loose reference, not @Relationship)

TripPlan ───────────────► [ItineraryItem]
  id: UUID               @Relationship(deleteRule: .cascade, inverse: \ItineraryItem.tripPlan)
  title, dates, pace...

CompletionRecord
  place: SavedPlace?     (nullable back-reference)
  tripPlan: TripPlan?    (nullable — a place can be completed standalone or as part of a trip)
  completedAt, rating, notes
```

**Why `ItineraryItem` uses a loose `savedPlaceID` reference, not a direct `@Relationship`:**
- A place can be deleted without cascading to invalidate the trip itinerary
- Planners may add non-place items (drive segments, rest stops) with no `SavedPlace`
- Avoids the CloudKit constraint that all relationship sides must be optional

**CloudKit compatibility constraints on relationships (MEDIUM confidence — inferred from NSPersistentCloudKitContainer docs and WWDC21):**
- All relationship targets must be optional (`SavedPlace?`, not `SavedPlace`)
- Cascade deletes sync correctly across devices
- Deny delete rules are incompatible with CloudKit sync (CloudKit can delete a record on one device; the deny rule would fire on another with no human intervention available — avoid deny rules entirely for CloudKit-synced stores)
- Use nullify or cascade only

**Schema evolution:**
- Use `VersionedSchema` + `SchemaMigrationPlan` from the start
- Export/import JSON carries `schemaVersion` field
- Lightweight migrations handle additive changes (new fields with defaults, new relationships)
- Custom migrations required when adding `#Unique` constraints or renaming stored fields

**`#Unique` and `#Index` macros (iOS 17+):**
- `#Unique<SavedPlace>([\.id])` — already handled by `@Attribute(.unique) var id: UUID`
- Add `#Index<SavedPlace>([\.statusRaw], [\.typeRaw], [\.region])` when filtering/sorting becomes slow
- Compound index `[\.region, \.statusRaw]` supports the regional filter query directly

**Inheritance (iOS 26+, from WWDC25 session 291):**
- SwiftData now supports `@Model` class inheritance (lightweight-migration-compatible)
- Useful if `CompletionRecord` needs subclassing for hike vs restaurant completion tracking
- Limit to iOS 26+ with `@available` guard; not needed in initial schema

---

## CloudKit Sync Strategy

**Configuration (from WWDC23 session 10195):**

```swift
// TripTrackerApp.swift
let schema = Schema([
    SavedPlace.self,
    TripPlan.self,
    ItineraryItem.self,
    CompletionRecord.self
])
let config = ModelConfiguration(
    schema: schema,
    cloudKitContainerIdentifier: "iCloud.lauterstar.TripTracker"
)
let container = try ModelContainer(for: schema, configurations: [config])
```

All four models go into one CloudKit private database. No public database is used until group trip sharing is a real product requirement.

**Private database only (until group trips):** SwiftData's CloudKit sync maps to the `.private` database by default. Shared trips would require a second `ModelConfiguration` with `databaseScope = .shared` (following the `NSPersistentCloudKitContainer` pattern from WWDC21 session 10015). This is out of scope for v1.

**Conflict resolution — last writer wins:**
- NSPersistentCloudKitContainer (and by extension SwiftData's CloudKit sync) resolves write conflicts using a last-writer-wins strategy based on record modification timestamps
- This is appropriate for personal single-user data (saved places, plans)
- For multi-device edits to the same `TripPlan`, the user's most recent change wins — acceptable UX for v1
- Do not implement custom conflict resolution for the private store; CloudKit handles it

**What is NOT synced via CloudKit (kept local only):**
- In-flight AI import draft state (transient, not persisted to SwiftData)
- Location permission status (OS-owned)
- Theme selection (UserDefaults, not SwiftData)
- Analytics event queue (Firebase SDK-owned)

**Offline behavior:**
- SwiftData with CloudKit writes to local SQLite first, syncs when connectivity returns
- The local store is always the source of truth for reads
- No offline degradation for the user — saves places offline, sees them immediately, CloudKit catches up in background
- `SavedPlace.updatedAt` timestamp enables detecting stale records if needed

---

## Service Layer: Protocol-Backed and Mockable

Every external dependency is behind a Swift protocol so tests never call live APIs.

### Service Protocols

```swift
// PlaceLookupService — geocoding and place search
protocol PlaceLookupService: Sendable {
    func geocode(query: String, near region: MKCoordinateRegion?) async throws -> [PlaceCandidate]
    func reverseGeocode(coordinate: CLLocationCoordinate2D) async throws -> PlaceAddress
}

// ImportService — TikTok/URL import pipeline
protocol ImportService: Sendable {
    func extractPlace(from url: URL) async throws -> ImportResult
}
struct ImportResult {
    let candidates: [PlaceCandidate]   // ranked by confidence
    let confidence: ImportConfidence    // high / medium / low / failed
    let sourceURL: URL
}

// PlannerEngine — trip assembly from saved places
protocol PlannerEngine: Sendable {
    func buildDayTrip(from places: [SavedPlace], constraints: TripConstraints) async throws -> TripPlan
    func buildMultiDayTrip(from places: [SavedPlace], constraints: TripConstraints) async throws -> TripPlan
    func feasibilityWarnings(for plan: TripPlan) -> [FeasibilityWarning]
}
```

**Concrete implementations:**

| Service | v1 Implementation | Future Alternative |
|---------|------------------|-------------------|
| `PlaceLookupService` | `MapKitLookupService` (MKLocalSearch + MKReverseGeocodingRequest — iOS 17+) | `GooglePlacesLookupService` if quality gap proven |
| `ImportService` | `URLImportService` (metadata extraction + optional AI call) | Enhanced AI pipeline with transcript/OCR |
| `PlannerEngine` | `LocalPlannerEngine` (deterministic greedy ordering, Haversine distances) | `AIPlannerEngine` (LLM-backed optimization) |

**Note on MKReverseGeocodingRequest vs CLGeocoder:** WWDC25 session 204 confirmed MapKit deprecates CLGeocoder in favor of `MKReverseGeocodingRequest` and `MKGeocodingRequest`. Use the MapKit APIs for iOS 26 target.

### TikTok URL Import Architecture

**Share Extension path (preferred):**

```
TikTok → iOS Share sheet → TripTrackerShareExtension (separate target)
  → writes pending URL to App Group shared container (UserDefaults suite or SQLite file)
  → main app reads pending URLs on foreground
  → ImportService.extractPlace(from: url)
  → ImportResult presented for user confirmation
  → user confirms → SavedPlace inserted into ModelContext
```

**Key implementation notes:**
- Share Extension and main app must share App Group `group.lauterstar.TripTracker`
- Extension uses `UTType.url` to filter for URL items from TikTok's share sheet
- Extension runs in-process with TikTok; keep it lightweight — write URL to shared container, exit
- Heavyweight AI extraction happens in the main app's background task, not the extension
- `Info.plist` activation rule: `NSExtensionActivationSupportsURL = true`
- User must tap "Open App" or the app polls on `sceneDidBecomeActive`

**Import pipeline stages (ordered by cost):**
1. URL metadata fetch (title tag, og:title, og:description) — fast, free
2. URL pattern matching (known TikTok place hashtag patterns) — deterministic
3. Optional AI extraction (send description + title to LLM, never raw coordinates) — paid, async
4. Geocoding via `PlaceLookupService` — resolves extracted name to coordinates
5. User confirmation with confidence badge — non-negotiable before save

**Duplicate detection at save time:**
- Haversine distance check against all existing `SavedPlace` coordinates with latitude/longitude set
- Threshold: 200m for point-of-interest deduplication (configurable)
- Run on background `@ModelActor` to avoid blocking main thread
- Surface result as `.sheet` with "Same place?" prompt before inserting

---

## Map Architecture

### MapKit SwiftUI APIs (iOS 17+)

From WWDC23 session 10043 (Meet MapKit for SwiftUI):

```swift
// Basic structure
Map(position: $cameraPosition, selection: $selectedPlace) {
    ForEach(visiblePlaces) { place in
        Annotation(place.name, coordinate: place.coordinate) {
            PlacePinView(place: place)  // custom SwiftUI view
        }
        .tag(place)
    }
}
.mapStyle(.standard)
.onMapCameraChange { context in
    // context.region gives current visible region for region-based filtering
    mapViewModel.visibleRegion = context.region
}
```

**Camera control:**
- Use `.region` camera position for regional filter ("show me Southern Utah")
- Use `.automatic` to frame all visible content
- `onMapCameraChange` drives region-based filtering — only query/display places within `context.region`

### Performance Strategy for Many Pins

**Clustering — MapKit for SwiftUI (iOS 17+) vs UIKit bridge:**
- The SwiftUI `Map` view with `ForEach` + `Annotation` does **not** expose `clusteringIdentifier` directly (this is an `MKAnnotationView` UIKit concept)
- For true automatic clustering at hundreds of pins, use `UIViewRepresentable` wrapping `MKMapView` with `clusteringIdentifier` on annotation views
- Alternatively, implement **software-side clustering**: group `SavedPlace` coordinates into clusters using a grid or k-means approach, then render one `Marker` per cluster with a count badge — this is the pattern recommended when `MKMapView` is not acceptable for the SwiftUI design

**Recommended approach for TripTracker (iOS 26 target):**
- Use SwiftUI `Map` with `Annotation` for correctness and design flexibility
- Implement region-based filtering: only pass places within `mapViewModel.visibleRegion` to the `ForEach` — this caps rendered annotations to the visible viewport naturally
- For densely-packed saves in one city, add software clustering: group by a coordinate grid cell appropriate to the zoom level, pass cluster annotations (not individual pins) when count exceeds a threshold (e.g., 5 per grid cell)
- Monitor actual performance; with the iOS 26 target MapKit may handle hundreds of annotations natively — verify before prematurely optimizing

**Region-based filter query (SwiftData + map camera):**
```swift
// In MapViewModel, bound to onMapCameraChange
func updateVisiblePlaces(region: MKCoordinateRegion) {
    let minLat = region.center.latitude - region.span.latitudeDelta / 2
    let maxLat = region.center.latitude + region.span.latitudeDelta / 2
    let minLon = region.center.longitude - region.span.longitudeDelta / 2
    let maxLon = region.center.longitude + region.span.longitudeDelta / 2

    let predicate = #Predicate<SavedPlace> {
        $0.latitude != nil && $0.longitude != nil &&
        $0.latitude! >= minLat && $0.latitude! <= maxLat &&
        $0.longitude! >= minLon && $0.longitude! <= maxLon
    }
    // Apply to @Query or manual FetchDescriptor
}
```

**`#Index` macro on latitude/longitude columns accelerates this predicate at scale.**

### State/Country Polygon Overlays (Tracking Layer)

The fill-map tracking layer (states/countries visited) is architecturally **separate** from the saved-pins layer.

**Implementation path:**
- Source GeoJSON boundary data for US states and world countries (Natural Earth data, Apache licensed)
- Parse GeoJSON into `[CLLocationCoordinate2D]` arrays at app launch (or lazily per region)
- Use `MapPolygon` (WWDC23) or a `UIViewRepresentable` `MKMapView` with `MKMultiPolygon` overlays
- Each `SavedPlace.country` and `SavedPlace.region` field drives which polygons are filled

**Composited view approach:**
- `TrackingMapView` is a **separate view** from `SavedPlacesMapView`, living in `Features/Tracking/`
- Do not overlay polygon fills on the pin map — the interaction semantics conflict (tapping a polygon to mark visited vs tapping a pin to see a place)
- The tracking tab shows a fill map; the map tab shows pins
- Shared base: both use the same MapKit `Map` component with different content builders

**Polygon performance:**
- US states: 50 polygons, some multi-polygon (Hawaii, Alaska islands) — manageable
- World countries: ~195 polygons, many complex — simplify coordinate precision to 3-4 decimal places to reduce point count; full precision is not visible at country-level zoom
- Load boundary data from a bundled JSON file in `Resources/`, not at runtime from a network source
- Use lazy loading: only add polygon overlays for visited states/countries, not all 195

---

## Feature Structure Assessment

The target structure from CLAUDE.md:

```
Features/
  Capture/        save/import flow
  Places/         place detail, lists, filters
  Map/            saved-place map
  Planner/        trip builder and itinerary views
  Tracking/       visited/completed record layer
  Settings/       privacy, sync, export/import, about
```

**Assessment: This structure holds. Observations:**

- `Capture/` should own the share extension result flow and the manual save sheet — both are entry points to the same `AddPlaceViewModel`
- `Map/` is a display consumer of `SavedPlace` data; it does not own any persistence
- `Planner/` will grow to own `TripPlan` + `ItineraryItem` CRUD and the `PlannerEngine` integration
- `Tracking/` owns `CompletionRecord` creation, the fill map, stats dashboard, and park progress — these are cohesive around "what have I done"
- `Home/` is missing from the target structure but exists in the codebase — add it as `Features/Home/` alongside the others

**Shared components that should live in `Core/` not in features:**
- `PlaceListRow` (used in Places list and Planner place picker) → `Core/Components/`
- `PlacePinView` (used in Map and potentially Planner map) → `Core/Components/`
- Duplicate detection logic → `Core/` or a `PlacesService` in `Services/`

---

## Swift 6 Concurrency Architecture

**High confidence from WWDC24 session 10169 ("Migrate your app to Swift 6") and WWDC25 session 268 ("Embracing Swift Concurrency").**

### Actor Isolation Rules for This App

```
@MainActor
├── All SwiftUI views (implicit via SwiftUI framework)
├── All @Observable ViewModels (when @MainActor-annotated)
├── ModelContext from environment (\. modelContext) — MainActor-bound
└── ThemeManager (@Observable, injected via environment)

Background actors
├── @ModelActor ImportProcessor  — AI extraction, geocoding, duplicate detection
├── @ModelActor BackupProcessor  — JSON export/import parsing
└── nonisolated services         — PlaceLookupService, ImportService (Sendable protocols)
```

**`@ModelActor` for background SwiftData work (from SwiftData documentation):**

```swift
@ModelActor
actor ImportProcessor {
    func checkForDuplicate(near coordinate: CLLocationCoordinate2D) async -> SavedPlace? {
        let predicate = #Predicate<SavedPlace> { place in
            place.latitude != nil  // approximate check; refine with Haversine in memory
        }
        let descriptor = FetchDescriptor<SavedPlace>(predicate: predicate)
        let candidates = (try? modelContext.fetch(descriptor)) ?? []
        return candidates.first { place in
            guard let lat = place.latitude, let lon = place.longitude else { return false }
            let dist = haversine(coordinate, CLLocationCoordinate2D(latitude: lat, longitude: lon))
            return dist < 200  // meters
        }
    }

    func insertPlace(_ place: SavedPlace) throws {
        modelContext.insert(place)
        try modelContext.save()
    }
}
```

**Key Swift 6.2 concurrency note (from WWDC25 session 245 "What's New in Swift"):**
- Swift 6.2 introduces "single-threaded by default" — async functions stay on the caller's actor unless explicitly `@concurrent`
- "Default actor isolation to main actor" is an opt-in build setting that makes `@MainActor` implicit across a module
- For TripTracker, annotate ViewModels explicitly with `@MainActor` rather than relying on inference — this is more explicit and forward-compatible
- Services should be `nonisolated` and conform to `Sendable` so they can be called from any actor

**MapKit on `@MainActor`:**
- `Map` view and all `MapContentBuilder` closures run on `@MainActor`
- `MKLocalSearch`, `MKReverseGeocodingRequest` are async but not actor-isolated — call from any actor, marshal results back to `@MainActor` for UI updates
- Never call `onMapCameraChange` mutations on a background actor

**SwiftData `@Query` in SwiftUI:**
- `@Query` is a property wrapper that automatically updates views when data changes
- It works exclusively in `@MainActor`-bound views
- For dynamic predicates (e.g., region-based map filter), either:
  1. Use `FetchDescriptor` in the ViewModel and refresh on camera change (more control)
  2. Pass a `Binding<Predicate<SavedPlace>>` to a child view that re-creates `@Query` — this causes view recreation, not ideal for map performance
  - **Recommendation:** Use `FetchDescriptor` + `@Observable` ViewModel for the map; reserve `@Query` for stable list views (Places list)

**`Sendable` requirements for service protocols:**
- `PlaceLookupService`, `ImportService`, and `PlannerEngine` must be `Sendable` (they cross actor boundaries)
- Concrete implementations must either be actors themselves or use only value types

---

## Data Flow: How Information Moves

### Place Save Flow (manual)

```
User input (AddPlaceView) 
  → AddPlaceViewModel (@MainActor)
  → PlaceLookupService.geocode() [async, nonisolated]
  → coordinate resolved → SavedPlace created
  → ImportProcessor.checkForDuplicate() [background actor]
  → if duplicate → show confirmation sheet
  → user confirms → modelContext.insert(place) [MainActor]
  → CloudKit sync (automatic, background)
  → @Query in PlacesView and SavedPlacesMapView updates reactively
```

### TikTok Import Flow

```
TikTok Share sheet → ShareExtension
  → writes URL to App Group UserDefaults
  → main app foregrounds → sceneDidBecomeActive
  → ImportCoordinator reads pending URLs
  → ImportService.extractPlace(url) [background, async]
  → ImportResult (candidates + confidence)
  → ImportConfirmView (@MainActor) shows candidate with confidence badge
  → user edits if needed → confirms
  → ImportProcessor.checkForDuplicate() [background]
  → if no dup → modelContext.insert → CloudKit sync
```

### Trip Planning Flow

```
PlannerView → user selects region + constraints
  → PlannerEngine.buildMultiDayTrip(places:constraints:) [nonisolated, async]
  → returns TripPlan (value type draft)
  → user reviews itinerary
  → user confirms → modelContext.insert(tripPlan) + insert(itineraryItems)
  → FeasibilityEngine.warnings(for: plan) → inline warnings shown
```

### Map Region Filter Flow

```
SavedPlacesMapView → Map view
  → onMapCameraChange → MapViewModel.visibleRegion updated (@MainActor)
  → MapViewModel recomputes visiblePlaces predicate
  → FetchDescriptor with lat/lon bounds predicate
  → modelContext.fetch() → [SavedPlace] → update ForEach
```

---

## Offline / Online Strategy

| Data | Offline Behavior | Online Behavior |
|------|-----------------|-----------------|
| Saved places (read) | Available immediately from local SwiftData store | CloudKit sync updates local store in background |
| Saved places (write) | Written to local store, queued for CloudKit | Sync on reconnect; last-writer-wins |
| TikTok import | URL saved to draft; AI extraction deferred until online | AI call + geocoding happen when connectivity returns |
| Trip plans | Read/write locally; plans created offline are valid | CloudKit syncs when available |
| State/country polygons | Bundled in app (GeoJSON in Resources/) | Never requires network |
| AI plan generation | Requires network; show "needs connection" gracefully | LLM call with structured prompt |
| Place search (geocoding) | Unavailable; surface error with "check connection" | MKLocalSearch or MKGeocodingRequest |

**Core principle from CLAUDE.md:** Local cache is for user-owned data only. Non-user-owned data (public place metadata, suggestions) stays cloud-backed with no broad on-device persistence.

---

## Suggested Build Order (Dependency Graph)

```
1. Models/
   SavedPlace ✓ (exists)
   TripPlan, ItineraryItem, CompletionRecord (not yet built)

2. Core/ foundation
   AuthManager (SIWA), AppEnvironment, error types

3. Services/ protocols + mock implementations
   PlaceLookupService protocol + MockPlaceLookupService
   ImportService protocol + MockImportService
   PlannerEngine protocol + LocalPlannerEngine

4. Features/Places/
   Capture (AddPlaceView, AddPlaceViewModel)
   List (PlacesView, PlaceDetailView, filter sheet)
   — First working vertical slice; proves SwiftData insert/list cycle

5. Features/Map/
   SavedPlacesMapView with real MapKit pins
   MapViewModel (region camera, filter predicate)
   — Proves geographic filter ("show me this region")

6. Features/Capture/ (Share Extension)
   ShareExtension target
   ImportConfirmView, ImportCoordinator
   URLImportService concrete implementation
   Duplicate detection

7. Features/Planner/
   TripPlan + ItineraryItem models
   Simple LocalPlannerEngine
   PlannerView + ItineraryView

8. Features/Tracking/
   CompletionRecord model
   Fill map (TrackingMapView with polygon overlays)
   Stats dashboard

9. Core/Auth (CloudKit + SIWA production wiring)
   — Test sync across two devices before any public release

10. Services/ AI + advanced import
    AI extraction in ImportService
    AIPlannerEngine
```

**Why this order:**
- Models before everything (no consumers can be built without the schema)
- Services as protocols before concrete implementations (enables unit testing from step 4)
- Places before Map (can test save/list without MapKit)
- Map before Planner (regional context is foundational to trip planning UX)
- Share Extension after the main import flow (extension is a thin trigger; the real logic is in the app)
- Tracking deferred (requires 20+ visited places to feel meaningful; not a day-one hook)
- Auth/CloudKit wired in entitlements already; full production testing saved for pre-release

---

## Scalability Considerations

| Concern | At 100 SavedPlaces | At 1,000 SavedPlaces | At 10,000 SavedPlaces |
|---------|-------------------|--------------------|----------------------|
| List performance | No issue; `@Query` + `List` handles this | Add `fetchLimit` pagination on list | Paginate with infinite scroll; section by region |
| Map pins | No issue; render all | Add region-based filtering (already planned) | Add software clustering; region filter mandatory |
| Duplicate check | Full scan on insert is fine | Full scan still fast (Haversine in memory after fetch) | Add spatial index or grid bucket on coordinates |
| CloudKit sync | Negligible | Sync of delta changes is fast | Monitor CloudKit record limits; consider archiving old completion records |
| SwiftData query | Instant | Add `#Index` on region/status | Add compound indexes; use `propertiesToFetch` for list views |
| Polygon overlays | 50 state + ~195 country polygons, all manageable | Same; boundary data is static | Same |

---

## Sources

- WWDC23 session 10043 — Meet MapKit for SwiftUI (HIGH confidence; camera control, Annotation, Marker, MapPolygon APIs)
- WWDC23 session 10195 — Model your schema with SwiftData (HIGH confidence; @Relationship, @Attribute, delete rules, VersionedSchema, ModelConfiguration with cloudKitContainerIdentifier)
- WWDC23 session 10187 — Meet SwiftData (HIGH confidence; @Model, @Query, ModelContext, ModelContainer)
- WWDC24 session 10137 — What's new in SwiftData (HIGH confidence; #Unique, #Index, #Expression, History API, PreviewModifier)
- WWDC24 session 10169 — Migrate your app to Swift 6 (HIGH confidence; @MainActor, Sendable, actor isolation, incremental migration strategy)
- WWDC24 session 10097 — Unlock the power of places with MapKit (HIGH confidence; Place ID, MKReverseGeocodingRequest, MKGeocodingRequest, deprecation of CLGeocoder)
- WWDC25 session 291 — SwiftData: Dive into inheritance and schema migration (HIGH confidence; model inheritance iOS 26+, VersionedSchema migration, FetchDescriptor.propertiesToFetch, History API for external changes)
- WWDC25 session 245 — What's new in Swift / Swift 6.2 (HIGH confidence; single-threaded by default, @concurrent, main actor default isolation mode)
- WWDC25 session 268 — Embracing Swift Concurrency (HIGH confidence; actor model progression, @MainActor, Sendable, actor-based data isolation)
- WWDC25 session 204 — Go further with MapKit (HIGH confidence; PlaceDescriptor, MKGeocodingRequest, MKReverseGeocodingRequest, CLGeocoder deprecation)
- WWDC21 session 10015 — Build apps that share data through CloudKit and Core Data (HIGH confidence; private/shared database architecture, NSPersistentCloudKitContainer, record zone sharing)
- WWDC23 session 10149 — Discover Observation in SwiftUI (HIGH confidence; @Observable macro, @State/@Environment/@Bindable decision tree, replacing ObservableObject)
- Apple documentation — App Extension support / App Groups (HIGH confidence; UserDefaults(suiteName:), shared container, Share Extension data flow)
- Apple documentation — ModelActor (MEDIUM confidence; page body not fully retrievable, supplemented by WWDC session knowledge)
- Existing codebase inspection — `SavedPlace.swift`, `PlaceEnums.swift`, `TripTrackerApp.swift`, `RootView.swift` (HIGH confidence; directly read)
- `docs/App-Triage.md`, `CLAUDE.md`, `.planning/PROJECT.md` (HIGH confidence; first-party project decisions)
