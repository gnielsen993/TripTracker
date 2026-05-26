# Phase 3: Adventure Tracking - Pattern Map

**Mapped:** 2026-05-25
**Files analyzed:** 18 (12 new + 3 modified + 3 test directories)
**Analogs found:** 16 / 18

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/Models/SchemaV2.swift` | model | CRUD | `TripTracker/Models/SchemaV1.swift` | exact |
| `TripTracker/Features/Tracking/TrackingView.swift` | component | request-response | `TripTracker/Features/Map/SavedPlacesMapView.swift` | exact |
| `TripTracker/Features/Tracking/TrackingMapView.swift` | component | event-driven | `TripTracker/Features/Map/SavedPlacesMapView.swift` (Map layer) | role-match |
| `TripTracker/Features/Tracking/GeoJSONLoader.swift` | service | file-I/O | `TripTracker/Services/PlaceLookupService.swift` | partial (async actor pattern) |
| `TripTracker/Services/NPSDataActor.swift` | service | request-response + CRUD | `TripTracker/Features/Capture/AddPlaceViewModel.swift` | role-match |
| `TripTracker/Features/Tracking/ParksListView.swift` | component | CRUD | `TripTracker/Features/Places/PlacesView.swift` | exact |
| `TripTracker/Features/Tracking/TrailsListView.swift` | component | CRUD | `TripTracker/Features/Places/PlacesView.swift` | exact |
| `TripTracker/Features/Tracking/StatsView.swift` | component | request-response | `TripTracker/Features/Map/FilterChipRow.swift` | role-match |
| `TripTracker/Features/Tracking/TrackingViewModel.swift` | store | request-response | `TripTracker/Core/SyncStatusManager.swift` | exact |
| `TripTracker/Resources/countries-50m.geojson` | config | file-I/O | none (data file) | no-analog |
| `TripTracker/Resources/us-states-20m.geojson` | config | file-I/O | none (data file) | no-analog |
| `TripTracker/Resources/trails.json` | config | file-I/O | none (data file) | no-analog |
| `TripTracker/App/TripTrackerApp.swift` (modify) | config | CRUD | itself | exact |
| `TripTracker/Features/Places/PlaceDetailView.swift` (modify) | component | CRUD | itself (lines 104-143) | exact |
| `TripTracker/App/RootView.swift` (modify) | component | request-response | itself | exact |
| `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` | test | CRUD | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` | exact |
| `TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift` | test | file-I/O | `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` | role-match |
| `TripTrackerTests/TrackingTests/NPSParserTests.swift` | test | request-response | `TripTrackerTests/Mocks/MockImportService.swift` | role-match |
| `TripTrackerTests/TrackingTests/StatsComputationTests.swift` | test | CRUD | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` | role-match |
| `TripTrackerTests/TrackingTests/SchemaV2Tests.swift` | test | CRUD | `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` | exact |
| `TripTrackerTests/Mocks/MockNPSService.swift` | utility | request-response | `TripTrackerTests/Mocks/MockImportService.swift` | exact |

---

## Pattern Assignments

### `TripTracker/Models/SchemaV2.swift` (model, CRUD)

**Analog:** `TripTracker/Models/SchemaV1.swift`

**Imports pattern** (lines 1-14):
```swift
import Foundation
import SwiftData

enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchemaV2.SavedPlace.self,
            SchemaV2.NationalPark.self,
            SchemaV2.Trail.self,
            SchemaV2.CompletionRecord.self
        ]
    }
}
```

**Core model pattern** (lines 23-116 of analog — raw-string fields + property-level defaults):
```swift
// CRITICAL: Property-level default values REQUIRED for CloudKit.
// CRITICAL: @Attribute(.unique) MUST NOT be used — incompatible with CloudKit.
// CRITICAL: No .deleteRule: .deny on relationships — incompatible with CloudKit.
// All enum-backed fields use raw strings + computed accessors (see typeRaw / statusRaw pattern).
@Model
final class SavedPlace {
    var id: UUID = UUID()
    var name: String = ""
    var typeRaw: String = "other"       // PlaceType.other
    var statusRaw: String = "saved"     // PlaceStatus.saved
    // ... all fields have property-level defaults
    var visitedAt: Date? = nil          // optional fields use = nil not no default
}
```

**Typealias pattern** (line 115 of analog):
```swift
// Top-level alias — all app code continues to use unqualified names.
typealias SavedPlace = SchemaV2.SavedPlace
typealias NationalPark = SchemaV2.NationalPark
typealias Trail = SchemaV2.Trail
typealias CompletionRecord = SchemaV2.CompletionRecord
```

**Migration rule** (from RESEARCH.md Pattern 3): Never pass `migrationPlan:` to `ModelContainer`. The V2 `SchemaV2.SavedPlace` must be an IDENTICAL frozen copy of `SchemaV1.SavedPlace` — same field names, same defaults, same init. The V2 schema adds new model types only.

---

### `TripTracker/App/TripTrackerApp.swift` (config — modify)

**Analog:** itself (`TripTracker/App/TripTrackerApp.swift`)

**Schema swap pattern** (lines 17-48 of existing file):
```swift
// BEFORE (line 17):
let schema = Schema(SchemaV1.models)

// AFTER (Phase 3 change — single line swap, no migrationPlan:):
let schema = Schema(SchemaV2.models)

// The three-strategy ModelContainer init block (CloudKit → local → in-memory)
// stays IDENTICAL. No other changes to TripTrackerApp.swift.
// No migrationPlan: argument — plan-less inferred migration is required.
```

**Three-strategy container pattern** (lines 27-48 of analog — copy verbatim, only schema line changes):
```swift
let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
if isTestEnvironment {
    if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
    if let c = try? ModelContainer(for: SchemaV2.SavedPlace.self) { return c }
    fatalError("TripTracker: ModelContainer init failed in test environment")
}
let cloudConfig = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
if let container = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
    return container
}
let localConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
if let container = try? ModelContainer(for: schema, configurations: [localConfig]) {
    return container
}
if let c = try? ModelContainer(for: schema, configurations: [memConfig]) { return c }
fatalError("TripTracker: ModelContainer init failed in all fallback strategies")
```

---

### `TripTracker/App/RootView.swift` (component — modify)

**Analog:** itself (`TripTracker/App/RootView.swift`)

**Tab addition pattern** (lines 15-31 of existing file):
```swift
// Phase 3 adds a Tracking tab. Copy the tab item pattern:
TabView {
    HomeView()
        .tabItem { Label("Home", systemImage: "house") }
    // ... existing tabs ...
    TrackingView()
        .tabItem { Label("Tracking", systemImage: "globe.americas.fill") }
    SettingsView()
        .tabItem { Label("Settings", systemImage: "gearshape") }
}
.tint(theme.colors.accent)
.environment(\.theme, theme)
// No new @State @Observable instances needed for TrackingView —
// TrackingViewModel is @State inside TrackingView itself (not app-root).
```

---

### `TripTracker/Features/Tracking/TrackingView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Map/SavedPlacesMapView.swift`

**Imports pattern** (lines 1-20 of analog):
```swift
import SwiftUI
import MapKit
import SwiftData
```

**ZStack hero + sheet pattern** (lines 67-133 of analog — the primary structural pattern):
```swift
struct TrackingView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @State private var sheetState: SheetState = .peek
    @State private var viewModel = TrackingViewModel()
    // @Query for visited parks/places drives polygon filtering

    var body: some View {
        ZStack(alignment: .bottom) {
            // Layer 0: Full-bleed globe (UIViewRepresentable)
            TrackingMapView(/* polygon + park data from viewModel */)
                .ignoresSafeArea(.all)

            // Layer 1: Reused BottomSheetView — same peek/full pattern as Map tab
            BottomSheetView(state: $sheetState) {
                VStack(spacing: 0) {
                    // Peek: stat chips + "Show all parks" toggle
                    // Full: segmented tab bar + ParksListView / TrailsListView
                }
            }
        }
        .toolbarVisibility(.hidden, for: .navigationBar)  // matches Map tab line 169
        .task {
            await viewModel.fetchParksIfNeeded(container: /* modelContainer */)
        }
    }
}
```

**Navigation bar hidden pattern** (line 169 of analog):
```swift
.toolbarVisibility(.hidden, for: .navigationBar)
```

**onChange for sheet state management** (lines 157-163 of analog):
```swift
.onChange(of: viewModel.showAllParks) { _, _ in
    // Update map annotations — passes new value to TrackingMapView via binding
}
```

---

### `TripTracker/Features/Tracking/TrackingMapView.swift` (component, event-driven)

**Analog:** `TripTracker/Features/Map/SavedPlacesMapView.swift` (Map layer, lines 70-90)

**No direct codebase analog** — `UIViewRepresentable` wrapping `MKMapView` is a new pattern for this project. Use the RESEARCH.md Pattern 1 excerpt as the primary reference.

**UIViewRepresentable shell pattern** (from RESEARCH.md Pattern 1):
```swift
import SwiftUI
import MapKit

struct TrackingMapView: UIViewRepresentable {
    let visitedPolygons: [MKOverlay]  // MKPolygon + MKMultiPolygon from GeoJSONLoader
    let visitedParkAnnotations: [MKPointAnnotation]
    let allParkAnnotations: [MKPointAnnotation]
    let showAllParks: Bool

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .realistic)
        mapView.delegate = context.coordinator
        let camera = MKMapCamera(
            lookingAtCenter: CLLocationCoordinate2D(latitude: 39, longitude: -98),
            fromDistance: 15_000_000,
            pitch: 0,
            heading: 0
        )
        mapView.setCamera(camera, animated: false)
        mapView.accessibilityLabel = "Adventure tracking map. Visited regions shown in teal."
        return mapView
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        // NEVER reset camera here — preserves user's pan/zoom (RESEARCH.md Pitfall 1)
        uiView.removeOverlays(uiView.overlays)
        uiView.addOverlays(visitedPolygons)
        uiView.removeAnnotations(uiView.annotations)
        let pins = showAllParks ? allParkAnnotations : visitedParkAnnotations
        uiView.addAnnotations(pins)
    }

    func makeCoordinator() -> GlobeOverlayCoordinator {
        GlobeOverlayCoordinator()
    }
}

// MKMapViewDelegate: must handle BOTH MKPolygon and MKMultiPolygon (Pitfall 2)
final class GlobeOverlayCoordinator: NSObject, MKMapViewDelegate, @unchecked Sendable {
    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let polygon = overlay as? MKPolygon {
            let r = MKPolygonRenderer(polygon: polygon)
            r.fillColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
            r.strokeColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)
            r.lineWidth = 1.5
            return r
        }
        if let multi = overlay as? MKMultiPolygon {
            let r = MKMultiPolygonRenderer(multiPolygon: multi)
            r.fillColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.5)
            r.strokeColor = UIColor(red: 0, green: 196/255, blue: 140/255, alpha: 0.8)
            r.lineWidth = 1.5
            return r
        }
        return MKOverlayRenderer()
    }

    // Park pins: MKMarkerAnnotationView via delegate (NOT SwiftUI Marker — only works in Map content builder)
    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        guard let point = annotation as? MKPointAnnotation else { return nil }
        let v = MKMarkerAnnotationView(annotation: point, reuseIdentifier: "park")
        v.glyphImage = UIImage(systemName: "leaf.fill")
        // tint set by caller based on visited state
        return v
    }
}
```

---

### `TripTracker/Features/Tracking/GeoJSONLoader.swift` (service, file-I/O)

**Analog:** `TripTracker/Services/PlaceLookupService.swift` (async protocol pattern, partial match — GeoJSONLoader has no direct analog in codebase)

**Actor isolation pattern** (from `SyncStatusManager.swift` lines 57-73 — background task pattern):
```swift
// GeoJSONLoader runs on a background actor (CPU-bound decode must not block main)
actor GeoJSONLoader {
    // Cache decoded polygons so re-opens of TrackingView skip re-parse
    private var countriesCache: [MKOverlay]? = nil
    private var statesCache: [MKOverlay]? = nil

    func loadVisitedCountryPolygons(visitedCountries: Set<String>) async throws -> [MKOverlay] {
        let all = try await loadAll(resource: "countries-50m.geojson")
        return all.filter { overlay in
            guard let name = (overlay as? MKPolygon)?.title else { return false }
            return visitedCountries.contains(name)
        }
    }

    private func loadAll(resource: String) async throws -> [MKOverlay] {
        guard let url = Bundle.main.url(forResource: resource, withExtension: nil),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return [] }
        // MKGeoJSONDecoder.decode() is SYNCHRONOUS — this actor isolation keeps it off main
        let decoder = MKGeoJSONDecoder()
        let objects = try decoder.decode(data)
        var overlays: [MKOverlay] = []
        for object in objects {
            guard let feature = object as? MKGeoJSONFeature else { continue }
            for geometry in feature.geometry {
                if let polygon = geometry as? MKPolygon { overlays.append(polygon) }
                else if let multi = geometry as? MKMultiPolygon { overlays.append(multi) }
            }
        }
        return overlays
    }
}
```

**Call site pattern** (from `AddPlaceViewModel.swift` lines 104-143 — async/await with defer):
```swift
// In TrackingViewModel.loadGeoJSON():
let loader = GeoJSONLoader()
let polygons = try await loader.loadVisitedCountryPolygons(visitedCountries: visitedSet)
// Then assign to @Published property on main actor:
await MainActor.run { self.visitedPolygons = polygons }
```

---

### `TripTracker/Services/NPSDataActor.swift` (service, request-response + CRUD)

**Analog:** `TripTracker/Features/Capture/AddPlaceViewModel.swift` (async save pattern, lines 148-173)

**@ModelActor pattern** (RESEARCH.md Pattern 4 — no existing codebase analog uses @ModelActor yet):
```swift
import Foundation
import SwiftData

// @ModelActor macro auto-generates modelContainer and modelContext properties.
// Never create a background ModelContext manually — use @ModelActor exclusively.
@ModelActor
actor NPSDataActor {
    func fetchAndCacheParks(apiKey: String) async throws {
        // Cache freshness gate (30 days)
        let descriptor = FetchDescriptor<NationalPark>(
            sortBy: [SortDescriptor(\.cachedAt, order: .reverse)]
        )
        if let first = try? modelContext.fetch(descriptor).first,
           Date().timeIntervalSince(first.cachedAt) < 30 * 24 * 3600 {
            return  // Cache fresh — skip fetch
        }

        let url = URL(string: "https://developer.nps.gov/api/v1/parks?limit=500&api_key=\(apiKey)")!
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(NPSParksResponse.self, from: data)

        // Delete old cache, insert fresh — SwiftData on @ModelActor context
        try? modelContext.delete(model: NationalPark.self)
        for park in response.data {
            // Pitfall 3: NPS latitude/longitude are STRING fields — convert explicitly
            guard let lat = Double(park.latitude), let lon = Double(park.longitude) else { continue }
            let model = NationalPark()
            model.parkCode = park.parkCode
            model.latitude = lat
            model.longitude = lon
            model.cachedAt = .now
            modelContext.insert(model)
        }
        try modelContext.save()
    }
}

// Codable response structs must be Sendable (cross actor boundary)
struct NPSParksResponse: Codable, Sendable { let data: [NPSPark] }
struct NPSPark: Codable, Sendable {
    let parkCode: String
    let name: String
    let fullName: String
    let description: String
    let latitude: String   // STRING not Double — NPS API returns strings
    let longitude: String
    let states: String
}
```

**Service protocol for mockability** (from `ImportService.swift` lines 26-37):
```swift
// Protocol enables MockNPSService in tests (same pattern as ImportService / PlaceLookupService)
protocol NPSService: Sendable {
    func fetchAndCacheParks(apiKey: String) async throws
}
```

---

### `TripTracker/Features/Tracking/TrackingViewModel.swift` (store, request-response)

**Analog:** `TripTracker/Core/SyncStatusManager.swift` (exact — @Observable @MainActor pattern)

**@Observable @MainActor pattern** (lines 1-47 of analog):
```swift
import Observation
import SwiftData

@Observable
@MainActor
final class TrackingViewModel {
    // MARK: - Observed State (mirrors SyncStatusManager pattern)
    var isLoadingParks: Bool = false
    var parksLoadError: String? = nil
    var showAllParks: Bool = false          // D-05: default OFF
    var visitedPolygons: [MKOverlay] = []   // populated by GeoJSONLoader
    var allParkAnnotations: [MKPointAnnotation] = []
    var visitedParkAnnotations: [MKPointAnnotation] = []

    // MARK: - Init (no-arg, no dependencies injected at init — mirrors ThemeManager)
    init() {}

    // MARK: - Async operations (mirrors SyncStatusManager.start() pattern)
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

**Environment injection pattern** (from `TripTrackerApp.swift` lines 13-14 — @State at app root):
```swift
// TrackingViewModel does NOT need app-root injection — it is @State inside TrackingView
// (unlike SyncStatusManager which needs app-wide access).
// In TrackingView:
@State private var viewModel = TrackingViewModel()
```

---

### `TripTracker/Features/Tracking/ParksListView.swift` (component, CRUD)

**Analog:** `TripTracker/Features/Places/PlacesView.swift` (exact — @Query subview pattern)

**@Query subview pattern** (lines 90-148 of analog — FilteredPlaceListContent):
```swift
// ParksListView follows the @Query-in-subview pattern from FilteredPlaceListContent.
// @Query lives in a private subview so it can be rebuilt with a predicate at init time.
struct ParksListView: View {
    @Environment(\.theme) private var theme
    var body: some View {
        ScrollView {
            LazyVStack(spacing: theme.spacing.s) {
                ParksListContent()
            }
        }
        .refreshable {
            // Pull-to-refresh triggers NPSDataActor re-fetch (RESEARCH.md error state spec)
        }
    }
}

private struct ParksListContent: View {
    @Query(sort: \NationalPark.name) private var parks: [NationalPark]
    @Environment(\.theme) private var theme
    @State private var selectedPark: NationalPark? = nil

    var body: some View {
        // Sort: visited first, then alphabetical (UI-SPEC §4 Parks tab)
        let sorted = parks.sorted { a, b in
            if a.isVisited != b.isVisited { return a.isVisited }
            return a.name < b.name
        }
        ForEach(sorted) { park in
            ParkRowView(park: park)
                .onTapGesture { selectedPark = park }
        }
        .sheet(item: $selectedPark) { park in
            ParkDetailSheet(park: park)
        }
    }
}
```

**List row pattern** (from `PlacesView.swift` lines 122-142 — swipe actions, row insets):
```swift
// ParkRowView reuses the list row visual contract:
// icon + name + badge capsule, using theme tokens throughout
// Visited badge: Capsule with theme.colors.accentMuted background (UI-SPEC §4)
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.s, leading: theme.spacing.l,
    bottom: theme.spacing.s, trailing: theme.spacing.l
))
```

**Empty state pattern** (from `PlacesView.swift` lines 29-54):
```swift
// Parks empty state (no parks visited yet):
VStack(spacing: theme.spacing.l) {
    Image(systemName: "building.columns.fill")
        .font(.system(size: 48))
        .foregroundStyle(theme.colors.textTertiary)
    Text("No parks visited yet")
        .font(theme.typography.headline)
        .foregroundStyle(theme.colors.textPrimary)
    Text("Mark national parks as visited to track your progress.")
        .font(theme.typography.body)
        .foregroundStyle(theme.colors.textSecondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, theme.spacing.xl)
}
```

---

### `TripTracker/Features/Tracking/TrailsListView.swift` (component, CRUD)

**Analog:** `TripTracker/Features/Places/PlacesView.swift` (exact — same @Query subview pattern as ParksListView)

Identical structural pattern to `ParksListView.swift` above. Substitute `NationalPark` with `Trail`, `isVisited` with `isCompleted`, `building.columns.fill` with `figure.hiking`, "Visited" badge with "Completed" badge, and `ParkDetailSheet` with `TrailDetailSheet`. All theme token usage and list row patterns are identical.

---

### `TripTracker/Features/Tracking/StatsView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Map/FilterChipRow.swift` (role-match — horizontal chip row pattern)

**Horizontal chip row pattern** (lines 19-70 of analog):
```swift
// StatsView renders a horizontal ScrollView of stat cards — same container as FilterChipRow
struct StatsView: View {
    let stats: TrackingStats
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: theme.spacing.s) {
                StatChipView(value: stats.placesVisited, label: "Places")
                StatChipView(value: stats.statesVisited, label: "States")
                StatChipView(value: stats.countriesVisited, label: "Countries")
                StatChipView(value: stats.parksVisited, label: "Parks")
                StatChipView(value: stats.trailsCompleted, label: "Trails")
            }
            .padding(.horizontal, theme.spacing.xl)
            .padding(.vertical, theme.spacing.s)
        }
    }
}

// StatChipView: large number + small label, surfaceElevated background (UI-SPEC §4)
struct StatChipView: View {
    let value: Int
    let label: String
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.xs) {
            Text("\(value)")
                .font(theme.typography.largeTitle)
                .foregroundStyle(theme.colors.textPrimary)
            Text(label)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .padding(theme.spacing.l)
        .background(
            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                .fill(theme.colors.surfaceElevated)
        )
        .accessibilityLabel("\(value) \(label)")
    }
}
```

---

### `TripTracker/Features/Places/PlaceDetailView.swift` (component — modify)

**Analog:** itself (lines 104-143 — Status section to be REPLACED)

**Existing Status section to replace** (lines 104-143 of existing file):
```swift
// EXISTING — REPLACE THIS ENTIRE BLOCK:
Section("Status") {
    Button { /* toggle */ } label: { Text("Mark as Visited") ... }
    if place.status == .visited {
        DatePicker("Visited Date", selection: ..., displayedComponents: .date)
    }
}
```

**Replacement pattern** (D-11/D-12 per RESEARCH.md Pattern 6, using `@Bindable` already in file):
```swift
// REPLACEMENT — D-11: prominent button when unvisited; D-12: ... menu for un-mark
Section("Status") {
    if place.status == .saved {
        // Prominent full-width "Mark as Visited" button (50pt min height per UI-SPEC)
        Button {
            place.status = .visited
            place.visitedAt = .now
        } label: {
            Text("Mark as Visited")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.accent)
                .frame(maxWidth: .infinity)
        }
        .listRowBackground(theme.colors.surface)
        .listRowInsets(EdgeInsets(
            top: theme.spacing.l, leading: theme.spacing.l,
            bottom: theme.spacing.l, trailing: theme.spacing.l
        ))
    } else {
        // Visited state: date display + always-visible compact DatePicker
        VStack(alignment: .leading, spacing: theme.spacing.s) {
            Text("Visited \(place.visitedAt?.formatted(date: .long, time: .omitted) ?? "")")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
            DatePicker(
                "Visited Date",
                selection: Binding(
                    get: { place.visitedAt ?? .now },
                    set: { place.visitedAt = $0 }
                ),
                displayedComponents: .date
            )
            .datePickerStyle(.compact)
        }
        .listRowBackground(theme.colors.surface)
    }
}
// Un-mark: toolbar ... menu (D-12 — secondary, not a visible primary button)
// Add to existing toolbar or .contextMenu:
// Button("Remove visited date", role: .destructive) {
//     place.status = .saved; place.visitedAt = nil
// }
```

**@Bindable pattern already in file** (line 22 — use existing `@Bindable var place`):
```swift
// Already present — no change needed:
@Bindable var place: SavedPlace
// SwiftData autosave handles all field changes — no explicit context.save()
```

---

## Shared Patterns

### @Observable @MainActor State Object
**Source:** `TripTracker/Core/SyncStatusManager.swift` lines 13-18
**Apply to:** `TrackingViewModel.swift`
```swift
@Observable
@MainActor
final class TrackingViewModel {
    // init() — no-arg, no dependency injection (mirrors ThemeManager/SyncStatusManager)
    // All async operations are async func, called from .task {} in the view
}
```

### Theme Token Usage
**Source:** `TripTracker/Features/Map/SavedPlacesMapView.swift` lines 53, 73-76
**Apply to:** All Phase 3 view files
```swift
@Environment(\.theme) private var theme
// Then use:
theme.colors.accent           // visited tint, primary CTA text
theme.colors.accentMuted      // visited/completed badge background
theme.colors.surface          // sheet background, list row background
theme.colors.surfaceElevated  // stat card background
theme.colors.textPrimary      // park name, trail name
theme.colors.textSecondary    // date strings, region labels
theme.colors.textTertiary     // unvisited icon tint, faint labels
theme.colors.border           // drag handle, dividers
theme.spacing.xs/s/m/l/xl/xxl // all spacing — never literals
theme.radii.md                // stat card corner radius
theme.radii.lg                // sheet corner radius (used by BottomSheetView)
theme.radii.pill              // chip corner radius
theme.typography.largeTitle   // stat numbers
theme.typography.headline     // section headers
theme.typography.body         // primary text, CTA labels
theme.typography.caption      // stat chip labels, dates
```

### BottomSheetView Reuse
**Source:** `TripTracker/Features/Map/BottomSheetView.swift` lines 21-107
**Apply to:** `TrackingView.swift`
```swift
// BottomSheetView is parameter-generic — zero changes to the component.
// TrackingView uses it identically to SavedPlacesMapView (lines 93-133):
@State private var sheetState: SheetState = .peek
BottomSheetView(state: $sheetState) {
    VStack(spacing: 0) {
        // Peek header: stat chip row + "Show all parks" toggle
        // Full: custom tab bar + ParksListView / TrailsListView
    }
}
// Animation is baked into BottomSheetView (.spring(response: 0.4, dampingFraction: 0.85))
// Reduce Motion also handled inside BottomSheetView — no extra work needed.
```

### SwiftData @ModelActor for Background Writes
**Source:** RESEARCH.md Pattern 4 (no codebase analog yet — first @ModelActor usage in project)
**Apply to:** `NPSDataActor.swift`
```swift
// @ModelActor macro generates modelContext automatically.
// Call site passes ModelContainer, not ModelContext:
let actor = NPSDataActor(modelContainer: container)
try await actor.fetchAndCacheParks(apiKey: apiKey)
// Never create ModelContext directly on a background thread.
```

### Raw-String Enum Fields on @Model
**Source:** `TripTracker/Models/SchemaV1.swift` lines 37-46 + `TripTracker/Models/PlaceEnums.swift`
**Apply to:** `SchemaV2.swift` (all new @Model types), `TripTracker/Models/TrackingEnums.swift`
```swift
// Store enums as raw strings (CloudKit-safe); expose typed computed property:
var difficultyRaw: String = "moderate"    // property-level default REQUIRED
var difficulty: TrailDifficulty {
    get { TrailDifficulty(rawValue: difficultyRaw) ?? .moderate }
    set { difficultyRaw = newValue.rawValue }
}
// Enum definition mirrors PlaceEnums.swift pattern:
enum TrailDifficulty: String, CaseIterable, Codable, Sendable {
    case easy, moderate, hard, strenuous
}
```

### #Predicate with Raw Strings
**Source:** `TripTracker/Features/Map/SavedPlacesMapView.swift` lines 199-205
**Apply to:** Stats computation in `TrackingViewModel.swift`, `StatsComputationTests.swift`
```swift
// Always use raw string values in #Predicate — enum types cannot be used directly:
let visitedPredicate = #Predicate<SavedPlace> { $0.statusRaw == "visited" }
let parksPredicate = #Predicate<NationalPark> { $0.isVisited == true }
// fetchCount avoids loading full objects for stats:
stats.placesVisited = (try? context.fetchCount(FetchDescriptor(predicate: visitedPredicate))) ?? 0
```

### Accessibility Labels
**Source:** `TripTracker/Features/Map/SavedPlacesMapView.swift` line 149, `FilterChipRow.swift` line 202
**Apply to:** All Phase 3 view components
```swift
.accessibilityLabel("Adventure tracking map. Visited regions shown in teal.") // map container
.accessibilityLabel("\(park.name), \(park.states), \(park.isVisited ? "Visited" : "Not visited")")
.accessibilityLabel("\(value) \(label)")  // stat chips
```

### Mock Service Pattern
**Source:** `TripTrackerTests/Mocks/MockImportService.swift` (exact — protocol + stubbed properties)
**Apply to:** `TripTrackerTests/Mocks/MockNPSService.swift`
```swift
import Foundation
@testable import TripTracker

struct MockNPSService: NPSService {
    var stubbedError: Error? = nil
    var callCount: Int = 0

    func fetchAndCacheParks(apiKey: String) async throws {
        if let error = stubbedError { throw error }
        // no-op stub — tests verify side effects via ModelContext
    }
}
```

### Test Container Helper
**Source:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` lines 14-20
**Apply to:** All `TrackingTests/` test files
```swift
// Standard in-memory container helper — copy this pattern into every test struct:
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV2.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

---

## No Analog Found

Files with no close match in the codebase (use RESEARCH.md patterns directly):

| File | Role | Data Flow | Reason |
|------|------|-----------|--------|
| `TripTracker/Resources/countries-50m.geojson` | config | file-I/O | Data file, not Swift code — download from Natural Earth, no code analog |
| `TripTracker/Resources/us-states-20m.geojson` | config | file-I/O | Data file — download from US Census TIGER / eric.clst.org |
| `TripTracker/Resources/trails.json` | config | file-I/O | Curated content file — must be authored; no existing bundled JSON in project |

For `TrackingMapView.swift` (UIViewRepresentable): no existing UIViewRepresentable in the project. Use RESEARCH.md Pattern 1 as the primary pattern reference and the `GlobeOverlayCoordinator` excerpt in that section above.

For `GeoJSONLoader.swift`: no `MKGeoJSONDecoder` usage exists in the project. Use RESEARCH.md Pattern 2 and the `actor GeoJSONLoader` excerpt in that section above.

---

## Metadata

**Analog search scope:** `TripTracker/` (all subdirectories), `TripTrackerTests/` (all subdirectories)
**Files scanned:** 30 Swift source files + 2 mock files
**Pattern extraction date:** 2026-05-25
