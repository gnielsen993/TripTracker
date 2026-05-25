# Phase 2: Core Save Loop — Pattern Map

**Mapped:** 2026-05-25
**Files analyzed:** 20 (13 new, 7 modified)
**Analogs found:** 20 / 20

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/Core/FilterState.swift` | store | event-driven | `TripTracker/Core/SyncStatusManager.swift` + `TripTracker/Theme/ThemeManager.swift` | exact |
| `TripTracker/Features/Capture/AddPlaceView.swift` | component | request-response | `TripTracker/Features/Settings/SettingsView.swift` (sheet + nav pattern) | role-match |
| `TripTracker/Features/Capture/PlaceSearchView.swift` | component | request-response | `TripTracker/Features/Settings/SettingsView.swift` (List + theme env) | role-match |
| `TripTracker/Features/Capture/AddPlaceConfirmView.swift` | component | request-response | `TripTracker/Features/Settings/SettingsView.swift` (Form/List pattern) | role-match |
| `TripTracker/Features/Capture/AddPlaceViewModel.swift` | service | request-response | `TripTracker/Core/SyncStatusManager.swift` (@Observable @MainActor) | exact |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | component | event-driven | `TripTracker/Features/Map/SavedPlacesMapView.swift` (stub to replace) + `TripTracker/App/RootView.swift` | role-match |
| `TripTracker/Features/Map/BottomSheetView.swift` | component | event-driven | `TripTracker/Theme/ThemePicker.swift` (theme env + GeometryReader-like pattern) | partial-match |
| `TripTracker/Features/Map/FilterChipRow.swift` | component | event-driven | `TripTracker/Theme/ThemePicker.swift` (chip + ForEach + active/inactive state) | exact |
| `TripTracker/Features/Map/PlaceCardView.swift` | component | request-response | `TripTracker/Theme/ThemePicker.swift` (PresetChip subcomponent pattern) | role-match |
| `TripTracker/Features/Places/PlacesView.swift` | component | CRUD | `TripTracker/Features/Places/PlacesView.swift` (stub) + `TripTracker/Features/Settings/SettingsView.swift` | role-match |
| `TripTracker/Features/Places/PlaceDetailView.swift` | component | CRUD | `TripTracker/Features/Settings/SettingsView.swift` (@Bindable + Form/List) | role-match |
| `TripTracker/Features/Settings/SettingsView.swift` | component | request-response | `TripTracker/Features/Settings/SettingsView.swift` (existing, modify) | exact |
| `TripTracker/App/TripTrackerApp.swift` | config | request-response | `TripTracker/App/TripTrackerApp.swift` (existing, modify) | exact |
| `TripTracker/App/RootView.swift` | component | event-driven | `TripTracker/App/RootView.swift` (existing, modify) | exact |
| `TripTracker/Services/PlaceLookupService.swift` | service | request-response | `TripTracker/Services/PlaceLookupService.swift` (existing, extend) | exact |
| `TripTracker/Info.plist` | config | — | existing Info.plist | exact |
| `TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift` | test | CRUD | `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` | exact |
| `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` | test | CRUD | `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` | exact |
| `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` | test | CRUD | `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` (in-memory container) | exact |
| `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` | test | CRUD | `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` (in-memory container) | exact |

---

## Pattern Assignments

### `TripTracker/Core/FilterState.swift` (store, event-driven)

**Analog:** `TripTracker/Core/SyncStatusManager.swift` + `TripTracker/Theme/ThemeManager.swift`

**Imports pattern** (SyncStatusManager.swift lines 1–11):
```swift
import Observation
// Note: FilterState does NOT need CloudKit or AppStorage — session-only state
```

**Class declaration + @Observable pattern** (SyncStatusManager.swift lines 17–18, ThemeManager.swift lines 13–15):
```swift
@Observable
@MainActor
final class FilterState {
```

**Init pattern** — no stored defaults needed (differs from ThemeManager which has UserDefaults):
```swift
// No init required — all properties have default values (unlike ThemeManager's UserDefaults init)
// Property-level defaults initialize the instance automatically
var selectedTypes: Set<PlaceType> = []
var selectedPriorities: Set<PlacePriority> = []
var showVisited: Bool = true
var showUnvisited: Bool = true
```

**Computed property pattern** (mirrors SyncStatusManager `private(set) var status`):
```swift
var hasActiveFilters: Bool {
    !selectedTypes.isEmpty || !selectedPriorities.isEmpty || !showVisited || !showUnvisited
}
```

**No UserDefaults backing** — FilterState is session-only. Do NOT add `didSet { UserDefaults... }` blocks (contrast with ThemeManager lines 19–26 which has `didSet` storage).

---

### `TripTracker/Features/Capture/AddPlaceViewModel.swift` (service, request-response)

**Analog:** `TripTracker/Core/SyncStatusManager.swift`

**Class declaration** (SyncStatusManager.swift lines 17–18):
```swift
@Observable
@MainActor
final class AddPlaceViewModel {
```

**Async task pattern** (SyncStatusManager.swift lines 63–74):
```swift
// Pattern: async function with Task internally; use `defer` for loading flags
func search(query: String, region: MKCoordinateRegion? = nil) async {
    guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
        searchResults = []
        return
    }
    isSearching = true
    defer { isSearching = false }
    // ... MKLocalSearch call
}
```

**Protocol conformance for mockability** (PlaceLookupService.swift lines 28–34):
```swift
// PlaceLookupService is already a Sendable protocol with async throws signature.
// AddPlaceViewModel depends on it for search — inject in init for testability.
// Pattern from MockPlaceLookupService:
struct MockPlaceLookupService: PlaceLookupService {
    var stubbedResults: [PlaceLookupResult] = []
    func search(query: String) async throws -> [PlaceLookupResult] { ... }
}
```

**Duplicate detection** — pure function, no SwiftData dependency at call site:
```swift
// Pure function: takes [SavedPlace] fetched by caller, returns first duplicate
func checkForDuplicate(
    coordinate: CLLocationCoordinate2D,
    in existingPlaces: [SavedPlace],
    thresholdMeters: Double = 500
) -> SavedPlace? {
    // Uses CLLocation.distance(from:) — no Haversine hand-rolling
}
```

**Save pattern** — ModelContext injection (matches SchemaV1Tests.swift lines 23–32):
```swift
// Inject ModelContext via init parameter (same as test helper pattern)
// context.insert(SavedPlace(...)) — no migrationPlan, no explicit context.save() needed
// SwiftData autosave fires on RunLoop cycle end
```

---

### `TripTracker/Features/Capture/AddPlaceView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Settings/SettingsView.swift`

**Environment injection pattern** (SettingsView.swift lines 9–11):
```swift
@Environment(\.theme) private var theme
@Environment(SyncStatusManager.self) private var syncStatusManager
// For AddPlaceView:
@Environment(\.theme) private var theme
@Environment(\.modelContext) private var context
```

**Sheet presentation pattern** (RootView.swift lines 36–40 shows overlay; use .sheet in caller):
```swift
// Caller presents:
.sheet(isPresented: $isAddingPlace) {
    AddPlaceView(onDismiss: { isAddingPlace = false })
}
// AddPlaceView itself uses NavigationStack for back navigation between steps
```

**NavigationStack wrapping** (SettingsView.swift line 14, PlacesView.swift line 12):
```swift
NavigationStack {
    // PlaceSearchView as root; navigate to AddPlaceConfirmView on result tap
}
```

**Theme-styled list row insets** (SettingsView.swift lines 20–25):
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```

---

### `TripTracker/Features/Capture/PlaceSearchView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Settings/SettingsView.swift` (List pattern)

**List + theme pattern** (SettingsView.swift lines 15–84):
```swift
List {
    Section {
        // "Use Current Location" as first static row
        Label("Use Current Location", systemImage: "arrow.location")
            .foregroundStyle(theme.colors.accent)
    }
    Section {
        ForEach(viewModel.searchResults) { result in
            // result row
        }
    }
}
.scrollContentBackground(.hidden)
.background(theme.colors.background)
```

**@State for search text** — standard SwiftUI pattern, no analog needed:
```swift
@State private var searchText: String = ""
// Use .searchable(text: $searchText) or custom TextField — NOT UISearchController
```

---

### `TripTracker/Features/Capture/AddPlaceConfirmView.swift` (component, request-response)

**Analog:** `TripTracker/Features/Settings/SettingsView.swift`

**Form/List with sections** (SettingsView.swift lines 15–84):
```swift
List {
    Section {
        TextField("Name", text: $viewModel.name)
            .font(theme.typography.body)
    }
    Section("Type") {
        // Type chip picker — ForEach(PlaceType.allCases)
    }
    // Duplicate warning inline — NOT a native alert
    // Save button at bottom
}
```

**@Bindable on @Observable** (ThemePicker.swift line 16):
```swift
// ThemePicker uses: @Bindable var manager = themeManager
// AddPlaceConfirmView equivalent:
@Bindable var viewModel: AddPlaceViewModel
// Then: $viewModel.name, $viewModel.selectedType
```

---

### `TripTracker/Features/Map/SavedPlacesMapView.swift` (component, event-driven)

**Analog:** `TripTracker/App/RootView.swift` (ZStack + overlay pattern)

**ZStack structure** (RootView.swift lines 13–43):
```swift
// RootView uses ZStack-like TabView with .overlay for the sync banner.
// SavedPlacesMapView uses explicit ZStack:
ZStack(alignment: .bottom) {
    Map(position: $cameraPosition, selection: $selectedPlace) {
        ForEach(places) { place in
            Marker(place.name, coordinate: place.coordinate)
                .tag(place)
                .tint(tint)
        }
    }
    .ignoresSafeArea()          // same pattern as theme wrapping in RootView
    .onMapCameraChange { context in
        visibleRegion = context.region
    }
    BottomSheetView(state: $sheetState) { ... }
}
.overlay(alignment: .bottomTrailing) {
    FABButton { isAddingPlace = true }
        .padding(.trailing, theme.spacing.l)
        .padding(.bottom, /* above sheet peek */ 0)
}
```

**Environment consumption** (RootView.swift lines 9–11):
```swift
@Environment(ThemeManager.self) private var themeManager
@Environment(SyncStatusManager.self) private var syncStatusManager
// SavedPlacesMapView equivalent:
@Environment(FilterState.self) private var filterState
@Environment(\.theme) private var theme
```

**Overlay pattern** (RootView.swift lines 38–42):
```swift
// The sync status banner uses .overlay(alignment: .top)
// FAB uses same pattern: .overlay(alignment: .bottomTrailing)
.overlay(alignment: .top) {
    if syncStatusManager.status != nil {
        SyncStatusBanner()
    }
}
```

**@State for local view state** (RootView.swift line 9 shows @Environment, not @State for managers):
```swift
@State private var selectedPlace: SavedPlace? = nil
@State private var cameraPosition: MapCameraPosition = .automatic
@State private var visibleRegion: MKCoordinateRegion? = nil
@State private var sheetState: SheetState = .peek
@State private var isAddingPlace: Bool = false
```

---

### `TripTracker/Features/Map/BottomSheetView.swift` (component, event-driven)

**Analog:** `TripTracker/Theme/ThemePicker.swift` (theme env + GeometryReader-adjacent sizing)

**Theme environment** (ThemePicker.swift lines 12–14):
```swift
@Environment(ThemeManager.self) private var themeManager
@Environment(\.theme) private var theme
// BottomSheetView:
@Environment(\.theme) private var theme
@Environment(\.accessibilityReduceMotion) private var reduceMotion
```

**UnevenRoundedRectangle** — use `.clipShape` for top-only corner radius:
```swift
.clipShape(
    UnevenRoundedRectangle(
        topLeadingRadius: theme.radii.lg,
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 0,
        topTrailingRadius: theme.radii.lg,
        style: .continuous
    )
)
```

**VStack anatomy** (ThemePicker.swift lines 17–51):
```swift
// ThemePicker uses VStack(alignment: .leading, spacing: theme.spacing.l)
// BottomSheetView uses VStack(spacing: 0) with themed spacing inside:
VStack(spacing: 0) {
    // Drag handle
    Capsule()
        .fill(theme.colors.border)
        .frame(width: 36, height: 4)
        .padding(.top, theme.spacing.s)
        .padding(.bottom, theme.spacing.s)
    content()
}
.frame(maxWidth: .infinity)
.background(theme.colors.surface)
```

**DragGesture snap** — apply only to handle capsule (not entire sheet), animate with reduceMotion check:
```swift
.gesture(
    DragGesture(minimumDistance: 4)
        .onChanged { dragOffset = $0.translation.height }
        .onEnded { value in
            let animation: Animation = reduceMotion
                ? .linear(duration: 0)
                : .spring(response: 0.4, dampingFraction: 0.85)
            withAnimation(animation) {
                state = /* snap logic */
                dragOffset = 0
            }
        }
)
```

---

### `TripTracker/Features/Map/FilterChipRow.swift` (component, event-driven)

**Analog:** `TripTracker/Theme/ThemePicker.swift` (PresetChip pattern + active/inactive states)

**ForEach chip pattern** (ThemePicker.swift lines 37–50):
```swift
// ThemePicker iterates ThemePreset.allCases with PresetChip
// FilterChipRow iterates PlaceType.allCases with type chips:
ScrollView(.horizontal, showsIndicators: false) {
    HStack(spacing: theme.spacing.s) {
        ForEach(PlaceType.allCases, id: \.self) { type in
            TypeChip(
                type: type,
                isSelected: filterState.selectedTypes.contains(type),
                theme: theme
            ) {
                // toggle in FilterState
            }
        }
    }
    .padding(.horizontal, theme.spacing.xl)
}
```

**Active/inactive chip styling** (ThemePicker.swift lines 74–83):
```swift
// ThemePicker: isSelected uses theme.colors.accent border vs theme.colors.border
.strokeBorder(
    isSelected ? theme.colors.accent : theme.colors.border,
    lineWidth: isSelected ? 2 : 1
)
// FilterChipRow active chip fill:
// Active: background = theme.colors.accentMuted, border = theme.colors.accent (1.5 pt)
// Inactive: background = theme.colors.surface, border = theme.colors.border (1 pt)
```

**Button + plain style** (ThemePicker.swift lines 62–93):
```swift
Button(action: onTap) {
    HStack(spacing: theme.spacing.xs) {
        Image(systemName: type.symbolName)
            .font(.system(size: 16))
        Text(type.displayName)
            .font(theme.typography.caption)
    }
    .padding(.vertical, theme.spacing.s)
    .padding(.horizontal, theme.spacing.m)
}
.buttonStyle(.plain)
```

**Environment consumption** (FilterChipRow reads FilterState):
```swift
@Environment(FilterState.self) private var filterState
@Environment(\.theme) private var theme
```

---

### `TripTracker/Features/Map/PlaceCardView.swift` (component, request-response)

**Analog:** `TripTracker/Theme/ThemePicker.swift` (PresetChip subcomponent — lines 53–94)

**Subcomponent pattern** (ThemePicker.swift lines 53–58):
```swift
private struct PresetChip: View {
    let preset: ThemePreset
    let isSelected: Bool
    let theme: Theme      // passed as value, not from @Environment
    let onTap: () -> Void
}
// PlaceCardView equivalent:
struct PlaceCardView: View {
    let place: SavedPlace
    // @Environment(\.theme) private var theme  ← use environment (not passed param)
}
```

**HStack layout** (PresetChip inner HStack, ThemePicker.swift lines 67–71):
```swift
HStack(spacing: theme.spacing.xs) {
    Image(systemName: place.type.symbolName)
        .font(.system(size: 20))
        .foregroundStyle(theme.colors.textSecondary)
    Text(place.name)
        .font(theme.typography.body)
        .foregroundStyle(theme.colors.textPrimary)
    Spacer()
    // Priority dot + status badge
}
.padding(theme.spacing.m)
.background(theme.colors.surfaceElevated)
.clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
```

---

### `TripTracker/Features/Places/PlacesView.swift` (component, CRUD)

**Analog:** `TripTracker/Features/Places/PlacesView.swift` (stub) + `TripTracker/Features/Settings/SettingsView.swift`

**NavigationStack + List** (SettingsView.swift lines 14–84):
```swift
NavigationStack {
    List {
        // ForEach(places) { place in PlaceRowView / PlaceCardView }
    }
    .navigationTitle("Places")
    .toolbar {
        ToolbarItem(placement: .navigationBarTrailing) {
            Button { isAddingPlace = true } label: {
                Image(systemName: "plus")
            }
            .tint(theme.colors.accent)
        }
    }
}
```

**List styling** (SettingsView.swift lines 15, 19–25):
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
// List background:
.scrollContentBackground(.hidden)
.background(theme.colors.background)
```

**Swipe-to-delete** — standard SwiftUI List pattern (no analog in codebase; use native):
```swift
.swipeActions(edge: .trailing) {
    Button(role: .destructive) {
        context.delete(place)
    } label: {
        Label("Delete", systemImage: "trash")
    }
}
```

**@Query subview-init pattern** (no existing analog in codebase — use RESEARCH.md Pattern 1):
```swift
// PlacesView owns FilterState, passes it to PlaceListContent child
// PlaceListContent.init builds @Query from FilterState values
struct PlaceListContent: View {
    @Query private var places: [SavedPlace]
    init(filterState: FilterState) {
        let typeRaws = filterState.selectedTypes.isEmpty
            ? PlaceType.allCases.map(\.rawValue)
            : Array(filterState.selectedTypes.map(\.rawValue))
        _places = Query(filter: #Predicate<SavedPlace> { place in
            typeRaws.contains(place.typeRaw)
        }, sort: \.name)
    }
}
```

---

### `TripTracker/Features/Places/PlaceDetailView.swift` (component, CRUD)

**Analog:** `TripTracker/Features/Settings/SettingsView.swift` + `TripTracker/Theme/ThemePicker.swift`

**@Bindable on @Model** (ThemePicker.swift line 16):
```swift
// ThemePicker: @Bindable var manager = themeManager (where themeManager is @Observable)
// PlaceDetailView: the @Model class conforms to Observable via SwiftData
@Bindable var place: SavedPlace
// Direct binding: $place.name, $place.typeRaw — SwiftData autosave fires on change
```

**Form / List sections** (SettingsView.swift lines 27–84):
```swift
Form {
    Section {
        TextField("Name", text: $place.name)
            .font(theme.typography.title)
    }
    Section("Type") {
        // TypeChipPicker(selected: $place.type)
    }
    Section("Priority") {
        // PriorityPicker(selected: $place.priority)
    }
    Section {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Text("Delete Place")
                .foregroundStyle(theme.colors.danger)
        }
    }
}
```

**Destructive button pattern** (SettingsView.swift lines 42–50):
```swift
Button(role: .destructive) {
    // delete action
} label: {
    Text("Sign Out")  // equivalent: "Delete Place"
}
```

**Delete confirmation** — `.confirmationDialog` (no analog in codebase; per RESEARCH.md Pattern 8):
```swift
.confirmationDialog(
    "Delete \(place.name)?",
    isPresented: $showDeleteConfirmation,
    titleVisibility: .visible
) {
    Button("Delete", role: .destructive) {
        context.delete(place)
        dismiss()
    }
    Button("Cancel", role: .cancel) {}
} message: {
    Text("This cannot be undone.")
}
```

---

### `TripTracker/Features/Settings/SettingsView.swift` (component, request-response — modify)

**Analog:** `TripTracker/Features/Settings/SettingsView.swift` (existing)

**Existing Location section** (SettingsView.swift lines 27–31 — the Privacy placeholder to replace):
```swift
// Current (replace this):
Section("Privacy") {
    Text("Location and data settings will live here.")
        .foregroundStyle(theme.colors.textSecondary)
}
// Replace with:
Section("Location") {
    VStack(alignment: .leading, spacing: theme.spacing.s) {
        Text("Location Access")
            .font(theme.typography.body)
            .foregroundStyle(theme.colors.textPrimary)
        Text("TripTracker uses your location for nearby places and local trip planning. Background location is never requested.")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textSecondary)
    }
    .listRowBackground(theme.colors.surface)
    .listRowInsets(EdgeInsets(
        top: theme.spacing.l,
        leading: theme.spacing.l,
        bottom: theme.spacing.l,
        trailing: theme.spacing.l
    ))
}
```

**ThemePicker already wired** (SettingsView.swift lines 17–25) — no change needed to Appearance section.

---

### `TripTracker/App/TripTrackerApp.swift` (config — modify)

**Analog:** `TripTracker/App/TripTrackerApp.swift` (existing)

**@State @Observable injection** (TripTrackerApp.swift lines 12–13):
```swift
@State private var themeManager = ThemeManager()
@State private var syncStatusManager = SyncStatusManager()
// Add:
@State private var filterState = FilterState()
```

**WindowGroup .environment chain** (TripTrackerApp.swift lines 52–55):
```swift
RootView()
    .environment(themeManager)
    .environment(syncStatusManager)
    // Add:
    .environment(filterState)
    .preferredColorScheme(themeManager.mode.preferredColorScheme)
```

**ModelContainer** — do NOT change container shape (TripTrackerApp.swift lines 15–48). No schema change in Phase 2.

---

### `TripTracker/App/RootView.swift` (component — modify)

**Analog:** `TripTracker/App/RootView.swift` (existing)

**@Environment consumption** (RootView.swift lines 9–11):
```swift
@Environment(ThemeManager.self) private var themeManager
@Environment(SyncStatusManager.self) private var syncStatusManager
// Add:
@Environment(FilterState.self) private var filterState
```

**TabView structure** — no structural change (RootView.swift lines 15–31). FilterState flows automatically via `.environment()` in TripTrackerApp.

---

### `TripTracker/Services/PlaceLookupService.swift` (service — modify)

**Analog:** `TripTracker/Services/PlaceLookupService.swift` (existing)

**PlaceLookupResult struct extension** (PlaceLookupService.swift lines 14–21):
```swift
// Current:
struct PlaceLookupResult: Sendable {
    let name: String
    let latitude: Double?
    let longitude: Double?
}
// Extend by adding:
    let locality: String?    // MKMapItem.placemark.locality
    let region: String?      // MKMapItem.placemark.administrativeArea
    let country: String?     // MKMapItem.placemark.country
// Keep existing Sendable conformance — all new fields are optional String, Sendable
```

**Protocol signature** — the existing `search(query:)` signature stays. `AddPlaceViewModel` will use a region-biased overload in its concrete impl but the protocol stays compatible.

---

### `TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift` (test, CRUD)

**Analog:** `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift`

**Test file structure** (SyncStatusManagerTests.swift lines 1–41):
```swift
import Testing
@testable import TripTracker

@MainActor
struct FilterStateTests {

    @Test func initialStateHasNoActiveFilters() {
        let state = FilterState()
        #expect(!state.hasActiveFilters)
        #expect(state.showVisited)
        #expect(state.showUnvisited)
    }

    @Test func clearAllResetsToDefaults() {
        let state = FilterState()
        state.selectedTypes.insert(.hike)
        state.showVisited = false
        state.clearAll()
        #expect(!state.hasActiveFilters)
        #expect(state.showVisited)
    }

    @Test func hasActiveFiltersWhenTypeSelected() {
        let state = FilterState()
        state.selectedTypes.insert(.restaurant)
        #expect(state.hasActiveFilters)
    }
}
```

**@MainActor struct** (SyncStatusManagerTests.swift line 13):
```swift
@MainActor
struct FilterStateTests {
```

**No makeContainer helper** — FilterState has no SwiftData dependency (contrast with SchemaV1Tests).

---

### `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` (test, CRUD)

**Analog:** `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` (pure logic test pattern)

**Test file structure** — pure function tests, no SwiftData container:
```swift
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct DuplicateDetectionTests {

    private func makeViewModel() -> AddPlaceViewModel {
        AddPlaceViewModel()
    }

    @Test func detectsDuplicateWithin500m() {
        let vm = makeViewModel()
        let place = SavedPlace(name: "Zion Narrows", latitude: 37.2996, longitude: -112.9480)
        let candidate = CLLocationCoordinate2D(latitude: 37.3000, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [place])
        #expect(result != nil)
    }

    @Test func noDuplicateWhenFarAway() {
        let vm = makeViewModel()
        let place = SavedPlace(name: "Grand Canyon", latitude: 36.1069, longitude: -112.1129)
        let candidate = CLLocationCoordinate2D(latitude: 37.2996, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [place])
        #expect(result == nil)
    }

    @Test func noDuplicateWhenEmptyList() {
        let vm = makeViewModel()
        let candidate = CLLocationCoordinate2D(latitude: 37.2996, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [])
        #expect(result == nil)
    }
}
```

---

### `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` (test, CRUD)

**Analog:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift`

**In-memory container helper** (SchemaV1Tests.swift lines 15–19):
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV1.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

**Insert + fetch pattern** (SchemaV1Tests.swift lines 22–32):
```swift
@Test func saveInsertsPlaceIntoContext() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let vm = AddPlaceViewModel(context: context)
    await vm.save(name: "Zion Narrows", type: .hike,
                  latitude: 37.2996, longitude: -112.9480)
    let results = try context.fetch(FetchDescriptor<SavedPlace>())
    #expect(results.count == 1)
    #expect(results.first?.name == "Zion Narrows")
    #expect(results.first?.type == .hike)
}
```

**Import Testing + SwiftData** (SchemaV1Tests.swift lines 9–11):
```swift
import Testing
import SwiftData
@testable import TripTracker
```

---

### `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` (test, CRUD)

**Analog:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift`

**Same in-memory container helper** — copy verbatim from SchemaV1Tests.swift lines 15–19.

**Edit + delete pattern** (extends SchemaV1Tests savedPlaceRoundTrip pattern):
```swift
@Test func inlineEditPersistsToContext() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let place = SavedPlace(name: "Original", type: .hike)
    context.insert(place)
    try context.save()
    // Simulate @Bindable edit — direct property mutation on @Model object
    place.name = "Updated"
    try context.save()
    let results = try context.fetch(FetchDescriptor<SavedPlace>())
    #expect(results.first?.name == "Updated")
}

@Test func deleteRemovesFromContext() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    let place = SavedPlace(name: "To Delete", type: .other)
    context.insert(place)
    try context.save()
    context.delete(place)
    try context.save()
    let results = try context.fetch(FetchDescriptor<SavedPlace>())
    #expect(results.isEmpty)
}
```

---

## Shared Patterns

### @Observable @MainActor Class Pattern
**Source:** `TripTracker/Core/SyncStatusManager.swift` lines 17–18 and `TripTracker/Theme/ThemeManager.swift` lines 13–15
**Apply to:** `FilterState`, `AddPlaceViewModel`
```swift
@Observable
@MainActor
final class ClassName {
```

### @Environment Injection Pattern
**Source:** `TripTracker/App/RootView.swift` lines 9–11; `TripTracker/Features/Settings/SettingsView.swift` lines 9–11
**Apply to:** All feature views that need `FilterState` or `theme`
```swift
@Environment(FilterState.self) private var filterState
@Environment(\.theme) private var theme
@Environment(ThemeManager.self) private var themeManager   // if preset/mode needed
```

### Theme Token Pattern — No Hard-Coded Values
**Source:** `TripTracker/Features/Settings/SettingsView.swift` lines 18–25; `TripTracker/Theme/ThemePicker.swift` lines 62–93
**Apply to:** ALL new view files
```swift
// Use only:
theme.colors.surface / .background / .surfaceElevated / .border / .textPrimary / .textSecondary
theme.spacing.xs / .s / .m / .l / .xl / .xxl
theme.radii.sm / .md / .lg / .pill
theme.typography.body / .caption / .callout / .headline / .title
// Never: Color("red"), 16, 0.3, 12
```

### List Row Theming
**Source:** `TripTracker/Features/Settings/SettingsView.swift` lines 19–25
**Apply to:** `PlacesView`, `AddPlaceView`, `PlaceDetailView`, `SettingsView` additions
```swift
.listRowBackground(theme.colors.surface)
.listRowInsets(EdgeInsets(
    top: theme.spacing.l,
    leading: theme.spacing.l,
    bottom: theme.spacing.l,
    trailing: theme.spacing.l
))
```

### Raw-String Enum Field Pattern
**Source:** `TripTracker/Models/SchemaV1.swift` lines 37, 45, 49, 51; computed vars lines 91–110
**Apply to:** All `@Model` field access and `#Predicate` filter construction
```swift
// Field declaration (never store enum directly):
var typeRaw: String = "other"
// Computed accessor:
var type: PlaceType {
    get { PlaceType(rawValue: typeRaw) ?? .other }
    set { typeRaw = newValue.rawValue }
}
// In #Predicate — always use rawValue string, never enum:
let raw = type.rawValue
_places = Query(filter: #Predicate<SavedPlace> { $0.typeRaw == raw })
```

### CloudKit-Safe @Model Property Pattern
**Source:** `TripTracker/Models/SchemaV1.swift` lines 35–52
**Apply to:** Any new `@Model` fields (Phase 2 adds none, but pattern governs `SavedPlace` usage)
```swift
// REQUIRED: property-level default for every non-optional field
var name: String = ""
var typeRaw: String = "other"
// NEVER: migrationPlan:, @Attribute(.unique)
```

### In-Memory Test Container Pattern
**Source:** `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` lines 15–19
**Apply to:** `AddPlaceViewModelTests`, `PlaceDetailTests`
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV1.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

### Swift Testing Framework Pattern
**Source:** `TripTrackerTests/FoundationTests/SyncStatusManagerTests.swift` lines 9–11, 13; `TripTrackerTests/FoundationTests/SchemaV1Tests.swift` lines 9–11
**Apply to:** All `CoreSaveLoopTests/` test files
```swift
import Testing
import SwiftData          // only in tests that need ModelContainer
@testable import TripTracker

@MainActor
struct TestGroupName {
    @Test func testFunctionName() async throws {
        #expect(condition)
    }
}
```

### @Bindable on @Observable / @Model
**Source:** `TripTracker/Theme/ThemePicker.swift` line 16
**Apply to:** `AddPlaceConfirmView` (binds to `AddPlaceViewModel`), `PlaceDetailView` (binds to `SavedPlace`)
```swift
// For @Observable class (AddPlaceViewModel):
@Bindable var viewModel: AddPlaceViewModel
// For @Model class (SavedPlace) — pass as non-optional @Bindable, not @State:
@Bindable var place: SavedPlace
```

### Accessibility Reduce Motion Check
**Source:** Research Pattern 3 (BottomSheetView) — no existing analog in codebase
**Apply to:** `BottomSheetView`, `FilterChipRow` animations
```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
// Usage:
let animation: Animation = reduceMotion ? .linear(duration: 0) : .spring(response: 0.4, dampingFraction: 0.85)
withAnimation(animation) { /* state change */ }
```

---

## No Analog Found

All Phase 2 files have close analogs. The following patterns have no existing codebase implementation and must be built from RESEARCH.md guidance:

| File | Pattern | Reason | RESEARCH.md Reference |
|------|---------|--------|----------------------|
| `BottomSheetView.swift` | DragGesture two-state snap | No existing custom sheet in codebase | Pattern 3 |
| `SavedPlacesMapView.swift` | `Map(position:selection:)` + `onMapCameraChange` | No MapKit usage yet | Pattern 4 |
| `PlaceSearchView.swift` | `MKLocalSearch` async/await + `CLLocationUpdate.liveUpdates()` | No location or search code yet | Patterns 5, 6 |
| `PlaceListContent` (subview) | `@Query` init injection pattern | No SwiftData `@Query` views yet | Pattern 1 |
| `AddPlaceViewModel.checkForDuplicate` | `CLLocation.distance(from:)` | No CoreLocation usage yet | Pattern 7 |

---

## Metadata

**Analog search scope:** `TripTracker/` (all subdirectories), `TripTrackerTests/`
**Files scanned:** 18 source files read directly
**Pattern extraction date:** 2026-05-25
**Key insight:** The project has a very consistent `@Observable @MainActor final class` pattern for shared state objects, a `@Environment(\.theme)` consumption pattern across all views, and a `import Testing / @MainActor struct` convention for all test files. Phase 2 must follow all three without deviation.
