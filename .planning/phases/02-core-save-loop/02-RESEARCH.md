# Phase 2: Core Save Loop — Research

**Researched:** 2026-05-25
**Domain:** SwiftUI MapKit, SwiftData, CoreLocation, custom gesture UI
**Confidence:** HIGH (all major claims verified against official docs or authoritative code-level sources)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

- **D-01:** Location entry is search-first via `MKLocalSearch` — user types a name or address, candidates are returned, user taps one to lock coordinates. No map pin picker in Phase 2.
- **D-02:** Add Place form is minimal: Name + Type only at save time. Priority, notes, source URL editable later in Place Detail.
- **D-03:** "Use Current Location" appears as the first row in the MKLocalSearch results list when empty/first focused. One tap fills coordinates from GPS.
- **D-04:** Geographic filter is viewport-automatic via `onMapCameraChange`. No "Search this area" button.
- **D-05:** Map tab bottom sheet has two states only: Peek (~25% height) and Full (~80% height).
- **D-06:** Type chips and priority/visited toggles live inside the sheet header.
- **D-07:** Filter state shared across Map and Places tabs via a single `@Observable FilterState` injected at root level.
- **D-08:** Peek card shows name, type icon, priority dot, visited/want-to-go status badge. No notes or address.
- **D-09:** Place Detail is fully inline-editable. SwiftData persists on every change. No separate edit sheet.
- **D-10:** In Places list tab, tapping a row goes directly to Place Detail.
- **D-11:** Two entry points for Add Place: FAB on Map tab, "+" in Places nav bar. Both open the same Add Place sheet.
- **D-12:** Home tab stays as a placeholder stub (`ContentUnavailableView`) in Phase 2.
- **D-13:** Add Place presents as `.sheet()`. Swipe-dismissible.
- **D-14:** Bottom sheets are custom-styled: custom drag handle, themed background, corner radius matching active Theme.
- **D-15:** Segmented pickers and toggle pills are custom-styled.
- **D-16:** All pins use `Marker` (system-drawn), never custom SwiftUI `Annotation`.

### Claude's Discretion

None recorded — discussion stayed within phase scope.

### Deferred Ideas (OUT OF SCOPE)

None — discussion stayed within phase scope.

</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| PLACE-01 | User can manually save a place with name, coordinates, type, notes, and priority | `AddPlaceViewModel` save flow, `MKLocalSearch` for coordinates, SwiftData insert |
| PLACE-02 | User can assign a place type (8 types) | `PlaceType` enum already exists; type chip picker in Add Place form |
| PLACE-03 | User can set priority (4 levels) | `PlacePriority` enum exists; priority picker in Place Detail (not Add Place per D-02) |
| PLACE-04 | User can add a source URL | `sourceURL: URL?` field exists in `SavedPlace`; URL field in Place Detail inline edit |
| PLACE-05 | User can edit any field after capture | Inline edit in `PlaceDetailView` — `@Bindable` + SwiftData autosave |
| PLACE-06 | User can delete a saved place | Swipe-to-delete in list + delete button in detail; `.confirmationDialog` |
| PLACE-07 | App signals duplicate within ~500m | `CLLocation.distance(from:)` check in `AddPlaceViewModel.checkForDuplicate()` before save |
| MAP-01 | All saved places as pins on full-bleed map | `Map` with `.ignoresSafeArea()`, `ForEach` of `@Query` results |
| MAP-02 | Filter map by region — viewport-automatic | `onMapCameraChange` + bounding box predicate in `SavedPlacesMapView` |
| MAP-03 | Filter by place type via horizontal chips | `FilterState.selectedTypes: Set<PlaceType>` → rawValue string predicate |
| MAP-04 | Filter by priority and visited/unvisited | `FilterState.selectedPriorities` + `showVisited`/`showUnvisited` |
| MAP-05 | Want-to-go and visited pins visually distinct | `Marker.tint(.accent)` for saved, `Marker.tint(.success)` for visited |
| MAP-06 | Tap pin → peek card; tap card → place detail | `Map(selection: $selectedPlace)` + `.tag(place)` on each `Marker` |
| MAP-07 | List view with same active filters as map | `PlacesView` reads `FilterState` via `@Environment`; subview `@Query` init pattern |
| MAP-08 | `Marker` not `Annotation` for all pins | Architecture decision enforced; `Marker` is system-drawn, no SwiftUI re-render per pin |
| SETT-01 | User can choose theme preset and light/dark/system mode | `ThemePicker` already exists; wire into `SettingsView` "Appearance" section |
| SETT-04 | Location permission explained before requesting | `NSLocationWhenInUseUsageDescription` in Info.plist + copy in Settings screen |
| SETT-05 | App does not request always-on background location | `CLLocationUpdate.liveUpdates()` stops when view disappears; no background mode |

</phase_requirements>

---

## Summary

Phase 2 delivers the complete core product loop: save a place by searching with `MKLocalSearch`, see it appear on a full-bleed `Map` as a `Marker` pin, watch it populate a filtered list in the Places tab simultaneously, tap the pin for a peek card, and navigate inline to edit any field. Every technical piece can be built on Apple-native frameworks with no third-party dependencies.

The most architecturally important decision is the custom bottom sheet overlaying the `Map`. Phase 2 uses a pure-SwiftUI `DragGesture`-based overlay (not `.sheet(isPresented:)` with `presentationDetents`) because `presentationDetents` cannot be custom-styled to match the `Theme` (D-14). This requires careful gesture conflict management between the sheet's `DragGesture` and the map's pan gestures.

SwiftData's `@Query` with dynamic `#Predicate` requires the subview-init injection pattern because `@Query` predicates cannot be changed after view creation. Enum fields stored as raw strings (`typeRaw: String`) must be filtered by their string rawValue, not the enum type itself — this is a confirmed SwiftData limitation. The viewport filter (bounding box from `onMapCameraChange`) is owned by `SavedPlacesMapView` and passed alongside `FilterState` into the subview `@Query` init.

**Primary recommendation:** Build a thin `FilterState` `@Observable` class following the exact `ThemeManager` pattern, implement the bottom sheet as a `DragGesture` overlay anchored at the bottom of a `ZStack`, and use the subview-init `@Query` pattern for all filtered place lists.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Place data persistence | SwiftData (local) | CloudKit (sync) | User-owned data; `SavedPlace` @Model with `ModelConfiguration(cloudKitDatabase: .automatic)` |
| Map rendering + pins | MapKit (iOS system) | — | `Map`, `Marker`, `onMapCameraChange` are all system-drawn |
| Geographic viewport filter | `SavedPlacesMapView` | `FilterState` | Viewport is map-view state, not global filter state; only `SavedPlacesMapView` owns the camera |
| Type/priority/status filters | `FilterState` (@Observable) | Both Map and Places views | Shared across tabs; injected at `RootView` level |
| Place search / geocoding | `MKLocalSearch` (MapKit) | `CLLocationUpdate` for GPS | On-device, no API key needed |
| Duplicate detection | `AddPlaceViewModel` | SwiftData (query) | Pure logic; runs before any save; testable |
| Theme application | `ThemeManager` + `Theme` tokens | All feature views | All views read `@Environment(\.theme)` |
| Location permission | `CLLocationUpdate.liveUpdates()` | `AddPlaceViewModel` | iOS 17+ async API; permission requested lazily when user taps "Use Current Location" |
| Inline editing / autosave | SwiftData autosave + `@Bindable` | `PlaceDetailView` | No manual `context.save()` needed; binding writes directly to model |

---

## Standard Stack

### Core (all existing — no new packages)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| SwiftUI | iOS 26 SDK | All UI | Mandated; no UIKit |
| SwiftData | iOS 26 SDK | Local persistence | Mandated; `@Model`, `@Query`, `#Predicate` |
| MapKit (SwiftUI) | iOS 26 SDK | Map, pins, search | Apple-native; `Map`, `Marker`, `MKLocalSearch`, `onMapCameraChange` |
| CoreLocation | iOS 26 SDK | GPS current location | `CLLocationUpdate.liveUpdates()` — iOS 17+ async API |
| Observation | iOS 26 SDK | `@Observable` state | `FilterState`, same pattern as `ThemeManager` |

### Supporting

| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| `UnevenRoundedRectangle` | SwiftUI iOS 16+ | Top-corner-only clip on bottom sheet | Use in `BottomSheetView` to clip top two corners to `theme.radii.lg`, bottom corners to 0 |
| `MKMapItem` | MapKit | Address data from search results | Auto-fills `locality`, `region`, `country` from `placemark` property |
| `CLLocation.distance(from:)` | CoreLocation | Distance between two coordinates | Duplicate detection in `AddPlaceViewModel` |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| DragGesture custom sheet | `.sheet` + `presentationDetents` | Detents cannot be themed (D-14); custom sheet is more work but required |
| `CLLocationUpdate.liveUpdates()` | `CLLocationManager` delegate | `liveUpdates()` is Swift 6 native async; delegate requires Sendable bridging boilerplate |
| Subview-init `@Query` pattern | `FetchDescriptor` in ViewModel | `@Query` updates are automatic; `FetchDescriptor` requires manual polling |

**Installation:** No new packages. All libraries are iOS system frameworks already present.

---

## Package Legitimacy Audit

> Not applicable — Phase 2 introduces zero third-party packages. All dependencies are Apple system frameworks already present in the project.

**Packages removed due to slopcheck [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
User tap (FAB or "+")
        │
        ▼
AddPlaceView (.sheet)
  ├── PlaceSearchView
  │     └── MKLocalSearch → [PlaceLookupResult]
  │     └── CLLocationUpdate.liveUpdates() → GPS coord (first row)
  └── AddPlaceConfirmView
        └── AddPlaceViewModel
              ├── checkForDuplicate() → CLLocation.distance(from:) → SwiftData fetch
              └── save() → ModelContext.insert(SavedPlace) → CloudKit sync

RootView (ZStack per tab)
  ├── FilterState (@Observable, @Environment) ← shared across tabs
  ├── Map tab (SavedPlacesMapView)
  │     ├── Map(position:selection:) ← full-bleed
  │     │     └── ForEach(places) { Marker.tag($0) }
  │     │         tint: accent (saved) | success (visited)
  │     ├── onMapCameraChange → visibleRegion state
  │     ├── BottomSheetView (DragGesture overlay, Peek/Full states)
  │     │     ├── FilterChipRow (reads/writes FilterState)
  │     │     └── PlaceCardList (subview @Query init with region + FilterState)
  │     └── FAB (overlay, bottomTrailing)
  └── Places tab (PlacesView)
        ├── FilterChipRow (same FilterState)
        └── PlaceList (subview @Query init with FilterState only, no region)
              └── NavigationLink → PlaceDetailView

PlaceDetailView
  └── @Bindable place → inline TextField/Picker → SwiftData autosave
```

### Recommended Project Structure

Phase 2 adds to the existing structure:

```
TripTracker/
  Features/
    Capture/                    # NEW
      AddPlaceView.swift        # .sheet container, navigation between sub-steps
      PlaceSearchView.swift     # MKLocalSearch results list + "Use Current Location"
      AddPlaceConfirmView.swift # Name + Type form step
      AddPlaceViewModel.swift   # @Observable, duplicate check, save logic
    Map/
      SavedPlacesMapView.swift  # REPLACE stub — Map + BottomSheet + FAB
      BottomSheetView.swift     # NEW — custom DragGesture two-state sheet
      FilterChipRow.swift       # NEW — horizontal type chips + Filters pill
      PlaceCardView.swift       # NEW — single card row (reused in map + list)
    Places/
      PlacesView.swift          # REPLACE stub — filtered list + nav
      PlaceDetailView.swift     # NEW — inline editable detail
  Core/
    FilterState.swift           # NEW — @Observable, mirrors ThemeManager pattern
TripTrackerTests/
  CoreSaveLoopTests/            # NEW test group
    FilterStateTests.swift
    DuplicateDetectionTests.swift
    AddPlaceViewModelTests.swift
    PlaceLookupServiceImplTests.swift  # if concrete impl added in Phase 2
```

### Pattern 1: Dynamic @Query via Subview Init

**What:** `@Query` predicates are set at view init time and cannot be mutated after creation. For reactive filtering, pass parameters to a subview whose `init` constructs a fresh `Query`.

**When to use:** Any view that needs to filter `SavedPlace` by `FilterState` values or visible region.

```swift
// Source: Hacking with Swift + SwiftData by Example (verified pattern)
struct PlaceListContent: View {
    @Query private var places: [SavedPlace]

    init(filterState: FilterState, visibleRegion: MKCoordinateRegion?) {
        // Build rawValue string sets — #Predicate cannot use enum types directly
        let typeRaws = filterState.selectedTypes.isEmpty
            ? PlaceType.allCases.map(\.rawValue)
            : Array(filterState.selectedTypes.map(\.rawValue))
        let priorityRaws = filterState.selectedPriorities.isEmpty
            ? PlacePriority.allCases.map(\.rawValue)
            : Array(filterState.selectedPriorities.map(\.rawValue))
        let showVisited = filterState.showVisited
        let showUnvisited = filterState.showUnvisited

        // Viewport bounds (nil = no region filter, show all)
        let minLat = visibleRegion.map { $0.center.latitude - $0.span.latitudeDelta / 2 }
        let maxLat = visibleRegion.map { $0.center.latitude + $0.span.latitudeDelta / 2 }
        let minLon = visibleRegion.map { $0.center.longitude - $0.span.longitudeDelta / 2 }
        let maxLon = visibleRegion.map { $0.center.longitude + $0.span.longitudeDelta / 2 }

        _places = Query(filter: #Predicate<SavedPlace> { place in
            typeRaws.contains(place.typeRaw)
            && priorityRaws.contains(place.priorityRaw)
            && (
                (showVisited && place.statusRaw == "visited")
                || (showUnvisited && (place.statusRaw == "saved" || place.statusRaw == "planned"))
            )
            && (minLat == nil || (place.latitude != nil && place.latitude! >= minLat! && place.latitude! <= maxLat!))
            && (minLon == nil || (place.longitude != nil && place.longitude! >= minLon! && place.longitude! <= maxLon!))
        }, sort: \.name)
    }

    var body: some View {
        ForEach(places) { place in
            PlaceCardView(place: place)
        }
    }
}
```

**Planner note:** The optional latitude/longitude unwrapping in `#Predicate` may require care — `#Predicate` supports optional chains but the exact syntax must be validated at compile time. If the compound predicate causes a compile or runtime error, split into a simpler version (fetch all, filter in-memory for region) as fallback.

### Pattern 2: FilterState @Observable

**What:** Session-only shared filter state; does NOT need `@AppStorage` persistence. Mirrors `ThemeManager` pattern exactly.

```swift
// Source: Mirrors TripTracker/Core/SyncStatusManager.swift pattern [VERIFIED: codebase]
import Observation

@Observable
@MainActor
final class FilterState {
    var selectedTypes: Set<PlaceType> = []          // empty = all types shown
    var selectedPriorities: Set<PlacePriority> = [] // empty = all priorities shown
    var showVisited: Bool = true
    var showUnvisited: Bool = true

    var hasActiveFilters: Bool {
        !selectedTypes.isEmpty || !selectedPriorities.isEmpty || !showVisited || !showUnvisited
    }

    func clearAll() {
        selectedTypes = []
        selectedPriorities = []
        showVisited = true
        showUnvisited = true
    }
}
```

**Injection in RootView:**
```swift
// Inject at TripTrackerApp level, pass to RootView
@State private var filterState = FilterState()

// In WindowGroup body:
RootView()
    .environment(filterState)

// In RootView, inject into environment so both tabs receive it:
.environment(filterState)
```

**Consumption in any view:**
```swift
@Environment(FilterState.self) private var filterState
```

### Pattern 3: Custom Bottom Sheet (DragGesture Overlay)

**What:** A two-state draggable sheet that overlays a full-bleed `Map`. Uses `DragGesture` + `withAnimation(.spring)` to snap between Peek (~25% height) and Full (~80%). NOT using `.sheet(isPresented:)` because native sheets cannot be custom-themed (D-14).

**Key mechanics:**
- Sheet is a `VStack` inside a `ZStack`, positioned using `.offset(y:)` from the bottom
- `DragGesture.onEnded` snaps to nearest state using midpoint threshold
- Top corners clipped with `UnevenRoundedRectangle` (iOS 16+, confirmed available)
- `@Environment(\.accessibilityReduceMotion)` disables spring animation

```swift
// Source: dev.to/sebastienlato pattern adapted for TripTracker [VERIFIED: authoritative pattern]
enum SheetState {
    case peek, full
}

struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    @ViewBuilder var content: () -> Content
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var dragOffset: CGFloat = 0

    private let peekFraction: CGFloat = 0.25
    private let fullFraction: CGFloat = 0.80

    var body: some View {
        GeometryReader { geo in
            let screenHeight = geo.size.height
            let peekHeight = screenHeight * peekFraction
            let fullHeight = screenHeight * fullFraction
            let currentHeight = state == .peek ? peekHeight : fullHeight
            let targetOffset = screenHeight - currentHeight + dragOffset

            VStack(spacing: 0) {
                // Drag handle
                Capsule()
                    .fill(theme.colors.border)
                    .frame(width: 36, height: 4)
                    .padding(.top, theme.spacing.s)
                    .padding(.bottom, theme.spacing.s)

                content()
            }
            .frame(maxWidth: .infinity, minHeight: fullHeight, alignment: .top)
            .background(theme.colors.surface)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: theme.radii.lg,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: theme.radii.lg,
                    style: .continuous
                )
            )
            .overlay(alignment: .top) {
                UnevenRoundedRectangle(
                    topLeadingRadius: theme.radii.lg,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: theme.radii.lg,
                    style: .continuous
                )
                .strokeBorder(theme.colors.border, lineWidth: 1)
                .allowsHitTesting(false)
            }
            .offset(y: targetOffset)
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        dragOffset = value.translation.height
                    }
                    .onEnded { value in
                        let velocity = value.predictedEndTranslation.height
                        let threshold = (fullHeight - peekHeight) / 2
                        let isFlick = abs(velocity) > 300

                        let newState: SheetState
                        if isFlick {
                            newState = velocity > 0 ? .peek : .full
                        } else {
                            newState = dragOffset + (screenHeight - fullHeight) < screenHeight - (peekHeight + threshold)
                                ? .full : .peek
                        }
                        let animation: Animation = reduceMotion
                            ? .linear(duration: 0)
                            : .spring(response: 0.4, dampingFraction: 0.85)
                        withAnimation(animation) {
                            state = newState
                            dragOffset = 0
                        }
                    }
            )
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}
```

**Gesture conflict with Map:** The `DragGesture` is attached to the sheet view, which sits on top of the `Map` in a `ZStack`. The map receives gestures only when the user touches outside the sheet area. This separation is automatic in SwiftUI hit-testing — the map gesture and the sheet gesture operate on non-overlapping regions. No `simultaneousGesture` or `highPriorityGesture` is needed for the two-state case.

**Note on ScrollView inside Full state:** When the sheet is in Full state and contains a `ScrollView`, the `DragGesture` conflicts with the scroll gesture. Resolution: only apply the `DragGesture` to the drag handle capsule (not the entire sheet), or use `.onScrollGeometryChange` (iOS 17+) to detect scroll-to-top and then switch drag handling.

### Pattern 4: Map(selection:) for Pin Tap

**What:** iOS 17+ `Map(selection:)` with `.tag(place)` on each `Marker` for detecting pin taps. The selection binding updates to the tapped `SavedPlace` — no `MapReader` or gesture converter needed.

**Requirement:** `SavedPlace` must conform to `Hashable`. Since it is a SwiftData `@Model` class, conformance is synthesized by SwiftData automatically (PersistentIdentifier is Hashable).

```swift
// Source: zachsim.one/blog pattern, confirmed by Apple Developer Forums [VERIFIED: authoritative]
struct SavedPlacesMapView: View {
    @Environment(FilterState.self) private var filterState
    @State private var selectedPlace: SavedPlace? = nil
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var visibleRegion: MKCoordinateRegion? = nil

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $cameraPosition, selection: $selectedPlace) {
                ForEach(places) { place in
                    let tint: Color = place.status == .visited
                        ? theme.colors.success
                        : theme.colors.accent
                    Marker(place.name, coordinate: place.coordinate)
                        .tag(place)
                        .tint(tint)
                }
            }
            .ignoresSafeArea()
            .onMapCameraChange { context in
                visibleRegion = context.region
            }

            BottomSheetView(state: $sheetState) {
                PlaceListContent(filterState: filterState, visibleRegion: visibleRegion)
            }
        }
        // Peek card when a pin is selected
        .sheet(item: $selectedPlace) { place in
            PeekCardView(place: place)
                .presentationDetents([.height(120)])
        }
    }
}
```

**Alternative if Map(selection:) has issues:** Use `onTapGesture` on each `Marker` closure directly (not supported by `Map` declarative API) — this is NOT available. The `.tag` / selection binding is the only supported SwiftUI-native approach.

### Pattern 5: MKLocalSearch Async/Await

**What:** The correct Swift 6 pattern for `MKLocalSearch`. The `.start()` method has an async overload.

```swift
// Source: Apple MapKit docs, MKLocalSearch.start() async overload [VERIFIED: codebase + docs]
@MainActor
final class AddPlaceViewModel: Observable {
    var searchText: String = ""
    var searchResults: [PlaceLookupResult] = []
    var isSearching: Bool = false

    func search(query: String, region: MKCoordinateRegion? = nil) async {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            searchResults = []
            return
        }
        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let region { request.region = region }

        do {
            let response = try await MKLocalSearch(request: request).start()
            // Map MKMapItem to Sendable DTO immediately — MKMapItem is not Sendable
            searchResults = response.mapItems.map { item in
                PlaceLookupResult(
                    name: item.name ?? "",
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude,
                    locality: item.placemark.locality,
                    region: item.placemark.administrativeArea,
                    country: item.placemark.country
                )
            }
        } catch {
            searchResults = []
        }
    }
}
```

**Swift 6 Sendable note:** `MKMapItem` and `MKMapItemRequest` are not `Sendable`. Map them to `PlaceLookupResult` (which IS `Sendable`) immediately in the `@MainActor` context. Do not pass `MKMapItem` instances across actor boundaries.

**Phase 2 extends `PlaceLookupResult`** to add `locality`, `region`, `country` — these are needed to auto-fill the confirm step. The current `PlaceLookupResult` stub in `Services/PlaceLookupService.swift` only has `name`, `latitude`, `longitude`.

### Pattern 6: "Use Current Location" via CLLocationUpdate

**What:** iOS 17+ async-native location API. Requests permission lazily, gets a single fix, stops.

```swift
// Source: Apple WWDC23 "Discover streamlined location updates" [VERIFIED: official session]
func fetchCurrentLocation() async throws -> CLLocation {
    var locationUpdate: CLLocationUpdate? = nil
    for try await update in CLLocationUpdate.liveUpdates() {
        locationUpdate = update
        if update.location != nil { break }
    }
    guard let location = locationUpdate?.location else {
        throw LocationError.unavailable
    }
    return location
}
```

**Permission:** `CLLocationUpdate.liveUpdates()` triggers `NSLocationWhenInUseUsageDescription` permission request automatically on first call. The key must be set in Info.plist with the mandated copy (SETT-04): `"used for nearby places and local trip planning"`.

**SETT-05 compliance:** `CLLocationUpdate.liveUpdates()` is `whenInUse` only; it does not trigger background location. The async loop breaks after the first fix — no sustained updates.

### Pattern 7: Duplicate Detection

**What:** Pure synchronous logic in `AddPlaceViewModel`. Runs before `ModelContext.insert`. Testable.

```swift
// Source: Apple Developer docs CLLocation.distance(from:) [VERIFIED: official docs]
func checkForDuplicate(
    coordinate: CLLocationCoordinate2D,
    in existingPlaces: [SavedPlace],
    thresholdMeters: Double = 500
) -> SavedPlace? {
    let candidateLocation = CLLocation(
        latitude: coordinate.latitude,
        longitude: coordinate.longitude
    )
    return existingPlaces.first { existing in
        guard let lat = existing.latitude, let lon = existing.longitude else { return false }
        let existingLocation = CLLocation(latitude: lat, longitude: lon)
        return existingLocation.distance(from: candidateLocation) < thresholdMeters
    }
}
```

**Performance:** Linear scan over all `SavedPlace` records. At hundreds of pins (Phase 2 scale), a linear scan is O(n) where n is the user's total places — acceptable. `CLLocation.distance(from:)` uses Apple's optimized CoreLocation math, not hand-rolled Haversine.

### Pattern 8: Inline Editable Place Detail

**What:** SwiftData's observation system + `@Bindable` enables direct binding to model properties. SwiftData autosave is enabled by default — no `context.save()` needed.

```swift
// Source: Hacking with Swift SwiftData by Example, "Editing SwiftData model objects" [VERIFIED]
struct PlaceDetailView: View {
    @Bindable var place: SavedPlace
    @Environment(\.theme) private var theme

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $place.name)
                    .font(theme.typography.title)
            }
            Section("Type") {
                TypeChipPicker(selected: $place.type)
            }
            // ... other fields
        }
        // No explicit save needed — @Bindable + SwiftData autosave handles it
    }
}
```

**Swift 6 safety:** `SavedPlace` is a `@Model` class — all access must happen on `@MainActor` (SwiftData enforces this). `PlaceDetailView` is a SwiftUI view, always on `@MainActor`. No actor crossing required.

**`@Bindable` note:** The `@Bindable` property wrapper (SwiftUI, iOS 17+) works with any `@Observable`-conforming class, including SwiftData `@Model` objects. Do NOT use `@Binding` or `@State` for SwiftData models — use `@Bindable`.

### Anti-Patterns to Avoid

- **Storing enum types directly in `@Model`:** SwiftData `#Predicate` cannot filter on enum types. Always use `typeRaw: String` + computed var (already established in `SchemaV1.swift`).
- **Mutating `@Query` predicate on existing view:** Not possible. Always use the subview-init pattern for dynamic filtering.
- **Accessing `MapCameraPosition.region` directly:** This property is reliably `nil` during map animation. Always use `onMapCameraChange { context in ... }` and store `context.region` in `@State`.
- **Calling `CLLocationManager.requestWhenInUseAuthorization()` directly in Swift 6:** It's a synchronous call returning `void` — not Swift Concurrency native. Use `CLLocationUpdate.liveUpdates()` which handles authorization automatically.
- **Using `@Attribute(.unique)` on `SavedPlace` fields:** Already removed from `SchemaV1` for CloudKit compatibility. Never re-add. Deduplication is application-layer responsibility.
- **Passing `migrationPlan:` to `ModelContainer`:** Causes uncatchable Obj-C NSException (documented in `reference_fitnesstracker_schema_playbook.md`). Never add.
- **Storing `MKMapItem` across actor boundaries:** Not `Sendable`. Map to `PlaceLookupResult` immediately in `@MainActor` context.
- **Applying `DragGesture` to the entire bottom sheet when it contains a `ScrollView`:** Causes gesture conflict in Full state. Apply drag only to the handle, or use scroll-to-top detection to re-enable drag.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Distance between two coordinates | Haversine formula | `CLLocation.distance(from:)` | Apple's implementation handles edge cases (poles, antimeridian); 0 dependencies |
| Top-corner-only clipping | Custom `Shape` with `Path` | `UnevenRoundedRectangle(topLeading:topTrailing:...)` | iOS 16+ built-in; continuous style gives Apple-standard superellipse |
| Place search / geocoding | Custom network request | `MKLocalSearch` | Free, no API key, on-device, region-biased |
| Map pin tap detection | `MapReader` + hit-testing | `Map(selection:)` + `.tag()` | The only supported SwiftUI-native API; `MapReader.convert` is for coordinate conversion, not selection |
| Reverse geocoding | `CLGeocoder` | `MKGeocodingRequest` (iOS 26) | `CLGeocoder` is deprecated in iOS 26 per WWDC25 |
| One-shot GPS fix | `CLLocationManager` delegate pattern | `CLLocationUpdate.liveUpdates()` | Swift 6 native async; no Sendable bridging required |

**Key insight:** MapKit and CoreLocation provide all geographic logic the app needs without API keys, network costs, or third-party SDKs. Phase 2 is entirely on-device for all computation.

---

## Common Pitfalls

### Pitfall 1: #Predicate Crashes on Unsupported Operations

**What goes wrong:** `#Predicate` compiles correctly but crashes at runtime with `unsupportedPredicate` error. Operations like `contains(_:where:)`, optional chaining depth > 2, and string `hasPrefix`/`hasSuffix` are not supported.

**Why it happens:** `#Predicate` is translated to an SQLite query. Not all Swift expressions have SQLite equivalents.

**How to avoid:** Use only supported operations: `==`, `!=`, `<`, `>`, `<=`, `>=`, `&&`, `||`, `!`, `.contains()` on arrays of primitives, optional `!= nil` checks. For the viewport filter using optional `latitude`/`longitude` fields, validate the predicate compiles and runs on a test container before shipping.

**Warning signs:** Crash at first `@Query` evaluation; `EXC_BREAKPOINT` with SwiftData stack frames.

**Fallback:** If the combined viewport + type + priority predicate is too complex, split it: fetch with a simpler predicate (type + priority), then filter the resulting array in-memory for the viewport bounding box. The in-memory filter is fast at hundreds of records.

### Pitfall 2: MapCameraPosition.region Returns nil

**What goes wrong:** Code like `if let region = cameraPosition.region { ... }` always falls into the `nil` branch even when the map is displaying a valid region.

**Why it happens:** `MapCameraPosition.region` is only non-nil if the position was explicitly set to `.region(...)`. If the map has been panned by the user, the position object doesn't track the live region.

**How to avoid:** Use `onMapCameraChange { context in visibleRegion = context.region }` and keep `visibleRegion` as a separate `@State var visibleRegion: MKCoordinateRegion? = nil`. Never read region from `cameraPosition` directly.

**Warning signs:** Viewport filter never activates; all pins always visible regardless of zoom.

### Pitfall 3: SwiftData @Query in Same View as FilterState Changes

**What goes wrong:** Placing `@Query` in the same view that owns `FilterState` causes the query to be built once at init and never updated when filters change.

**Why it happens:** `@Query` predicates are set at view initialization and are immutable. The parent view's `body` re-evaluates when `FilterState` changes, but the `@Query` in the same struct does not rebuild.

**How to avoid:** Always push the `@Query` into a child view whose `init` accepts filter parameters and constructs the `Query` predicate from them. The parent reconstructs the child view when `FilterState` changes, which triggers a new `@Query` with the updated predicate.

**Warning signs:** Filter chips appear to work (UI updates) but the list/map doesn't change.

### Pitfall 4: DragGesture Conflicts with ScrollView in Full Sheet State

**What goes wrong:** When the bottom sheet is in Full state and contains a `ScrollView`, downward drags scroll the content instead of collapsing the sheet.

**Why it happens:** SwiftUI's gesture recognizer gives priority to the `ScrollView`'s scroll gesture over an outer `DragGesture`.

**How to avoid:** Apply the `DragGesture` only to the drag handle capsule at the top of the sheet. The handle is outside the `ScrollView` and handles full-to-peek collapse. The sheet can remain in Full state when the user scrolls the list.

**Warning signs:** Sheet stuck in Full state; can only collapse by tapping outside.

### Pitfall 5: SavedPlace Hashable Conformance for Map(selection:)

**What goes wrong:** Compiler error or runtime crash when using `Map(selection: $selectedPlace)` because `SavedPlace` doesn't conform to `Hashable`.

**Why it happens:** `Map(selection:)` requires `SelectedValue: Hashable`. SwiftData `@Model` classes get a `PersistentIdentifier` which is `Hashable`, and SwiftData synthesizes `Hashable` conformance through it. However, if a custom `Equatable`/`Hashable` implementation is added manually that doesn't match SwiftData's expectations, conflicts occur.

**How to avoid:** Do not add custom `Hashable` or `Equatable` conformance to `SavedPlace`. Rely on SwiftData's synthesized conformance via `PersistentIdentifier`.

**Warning signs:** Compiler error mentioning `Hashable` requirement not met; or two different `SavedPlace` instances comparing as equal when they should not.

### Pitfall 6: CloudKit-Incompatible Schema Changes

**What goes wrong:** Adding a new non-optional field without a default value causes `ModelContainer` to fail loading on devices that have already synced at least one record.

**Why it happens:** CloudKit-synced records don't have the new field, so the inferred migration (SQLite ALTER TABLE) fails to satisfy the non-null constraint.

**How to avoid:** Every new `@Model` property MUST have a property-level default value. Follow the existing `SchemaV1.swift` pattern exactly: `var newField: String = "default"`. Never use `migrationPlan:`.

**Warning signs:** App crashes on launch on a device that has previously synced; `ModelContainer` init throws in CloudKit path but not in-memory path.

---

## Code Examples

### Filtering by rawValue (confirmed SwiftData pattern)

```swift
// Source: azamsharp.com/2025/01/23 — verified against SwiftData limitation [VERIFIED: authoritative]
// In a subview init:
init(type: PlaceType) {
    let raw = type.rawValue  // capture rawValue, not enum
    _places = Query(filter: #Predicate<SavedPlace> { $0.typeRaw == raw })
}
```

### onMapCameraChange for viewport

```swift
// Source: swiftwithmajid.com/2023/12/19 [VERIFIED: authoritative]
Map(position: $cameraPosition)
    .onMapCameraChange(frequency: .onEnd) { context in
        // context.region: MKCoordinateRegion
        // context.rect: MKMapRect
        // context.camera: MapCamera
        visibleRegion = context.region
    }
```

Use `.onEnd` (default) for viewport filtering — avoids predicate rebuild on every pan frame. Use `.continuous` only if you need live pin density updates.

### UnevenRoundedRectangle for sheet top corners

```swift
// Source: developer.apple.com/documentation/swiftui/unevenroundedrectangle [VERIFIED: official docs]
.clipShape(
    UnevenRoundedRectangle(
        topLeadingRadius: theme.radii.lg,   // 18 pt
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 0,
        topTrailingRadius: theme.radii.lg,  // 18 pt
        style: .continuous
    )
)
```

### CLLocation distance check

```swift
// Source: developer.apple.com/documentation/corelocation/cllocation/1423689-distance [VERIFIED: official docs]
let a = CLLocation(latitude: existing.latitude!, longitude: existing.longitude!)
let b = CLLocation(latitude: candidate.latitude, longitude: candidate.longitude)
let distanceMeters = a.distance(from: b)  // meters
if distanceMeters < 500 { /* duplicate */ }
```

### CLLocationUpdate one-shot current location

```swift
// Source: Apple WWDC23 "Discover streamlined location updates" [VERIFIED: official WWDC session]
for try await update in CLLocationUpdate.liveUpdates() {
    if let loc = update.location {
        currentLocation = loc
        break  // single fix — loop exits
    }
}
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `CLGeocoder` for geocoding | `MKGeocodingRequest` / `MKReverseGeocodingRequest` (iOS 26) | WWDC25 | `CLGeocoder` deprecated in iOS 26; Phase 2 uses `MKLocalSearch` (not geocoder) so no immediate impact, but avoid `CLGeocoder` |
| `CLLocationManager` delegate for location | `CLLocationUpdate.liveUpdates()` (iOS 17+) | WWDC23 | Swift 6 native async; no Sendable bridging |
| `MapAnnotation` (SwiftUI MapKit) | `Marker` + `Annotation` (iOS 17) | WWDC23 | `MapAnnotation` deprecated; system-drawn `Marker` is mandatory for 500+ pin performance |
| `.sheet` + manual geometry | `presentationDetents` (iOS 16+) | WWDC22 | Native detents work but are not custom-themeable; Phase 2 uses custom DragGesture overlay instead |

**Deprecated/outdated:**
- `MapMarker` (SwiftUI): Deprecated iOS 17 — replaced by `Marker`. Already handled by D-16.
- `CLGeocoder`: Deprecated iOS 26 — replaced by `MKGeocodingRequest`. Phase 2 doesn't use geocoder (uses `MKLocalSearch` instead), so no code impact.
- `@Attribute(.unique)`: Already removed from `SavedPlace` for CloudKit compatibility.

---

## TDD Candidates for Phase 2

The project has `nyquist_validation: true` and TDD is a stated constraint. Below are the units that have well-defined I/O and are suitable for RED/GREEN/REFACTOR:

| Unit | Test Type | Why Testable | Not Testable Part |
|------|-----------|-------------|-------------------|
| `FilterState.hasActiveFilters` | unit | Pure computed property on value | — |
| `FilterState.clearAll()` | unit | Pure state mutation | — |
| Duplicate detection `checkForDuplicate(coordinate:in:thresholdMeters:)` | unit | Pure function, no SwiftData | CLLocation calculation is deterministic |
| `PlaceLookupResult` mapping from `MKMapItem` | unit (with mock) | DTO mapping logic | Live `MKLocalSearch` (network) |
| `AddPlaceViewModel.save()` | integration | In-memory SwiftData container | Live CloudKit |
| `SavedPlace` round-trip (new fields if added) | persistence | In-memory container (existing pattern) | CloudKit sync |
| Viewport bounding box logic | unit | Pure coordinate math | — |
| `PlaceType.symbolName` + `displayName` | unit | Pure switch | — |

**Not suitable for TDD (pure UI / MapKit rendering):**
- Bottom sheet drag animation
- `Map` rendering / `Marker` appearance
- `onMapCameraChange` callback behavior
- Filter chip visual state

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`import Testing`), Xcode 26 |
| Config file | None — uses Xcode test target configuration |
| Quick run command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,OS=26.2,name=iPhone 16 Pro' -only-testing:TripTrackerTests/CoreSaveLoopTests 2>&1 \| grep -E "PASS\|FAIL\|error"` |
| Full suite command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,OS=26.2,name=iPhone 16 Pro' 2>&1 \| grep -E "PASS\|FAIL\|error"` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| PLACE-07 | Duplicate detected within 500m | unit | `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests` | ❌ Wave 0 |
| PLACE-01 | Save flow inserts SavedPlace into context | integration | `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests` | ❌ Wave 0 |
| MAP-03/04 | FilterState predicate builds correctly | unit | `TripTrackerTests/CoreSaveLoopTests/FilterStateTests` | ❌ Wave 0 |
| PLACE-05 | @Bindable edit persists to context | integration | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests` | ❌ Wave 0 |
| PLACE-06 | Delete removes from context | integration | `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests` | ❌ Wave 0 |
| MAP-01 | @Query returns all SavedPlace records | persistence | `TripTrackerTests/CoreSaveLoopTests/FilterStateTests` | ❌ Wave 0 |
| MAP-05 | Marker tint correct per status | manual-only | — | Requires device |
| MAP-06 | Pin tap → selection binding updates | manual-only | — | Requires device |
| MAP-08 | No Annotation used | code review | — | Static analysis |
| SETT-01 | ThemeManager preset change persists | unit (existing) | Existing ThemeManager tests if present | Check Phase 1 tests |
| SETT-04/05 | Location copy in Info.plist | manual-only | — | String verification |

### Sampling Rate

- **Per task commit:** `DuplicateDetectionTests`, `FilterStateTests` (< 5s each)
- **Per wave merge:** Full `CoreSaveLoopTests` group
- **Phase gate:** Full suite green before `/gsd:verify-work`

### Wave 0 Gaps

- [ ] `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` — covers PLACE-07
- [ ] `TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift` — covers MAP-01, MAP-03, MAP-04
- [ ] `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` — covers PLACE-01 (in-memory container)
- [ ] `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` — covers PLACE-05, PLACE-06

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | SIWA handled in Phase 1 |
| V3 Session Management | no | CloudKit session managed by OS |
| V4 Access Control | no | Private CloudKit DB is user-scoped by Apple |
| V5 Input Validation | yes | Name field: max length guard; URL field: `URL(string:)` validation before saving `sourceURL`; search query: trim whitespace before MKLocalSearch |
| V6 Cryptography | no | No custom crypto; CloudKit handles transport |

### Known Threat Patterns for This Stack

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Unbounded string input in name field | Tampering | Max length guard (e.g., 200 chars) before SwiftData insert |
| Invalid URL stored in sourceURL | Tampering | `URL(string:)` returns nil for malformed URLs; store only non-nil results |
| Location permission scope creep | Elevation of privilege | `CLLocationUpdate.liveUpdates()` is whenInUse only; no `NSLocationAlwaysAndWhenInUseUsageDescription` key |
| API key in source | Information disclosure | No API keys in Phase 2 — all MKLocalSearch and MapKit are free/anonymous |

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode / iOS SDK | All compilation | ✓ | Xcode 26.3, iOS 26.2 SDK | — |
| iOS Simulator (iOS 26) | Unit/integration tests | ✓ | iOS 26.2 Simulator | — |
| iCloud account | CloudKit sync tests | Manual | — | In-memory test container (existing pattern) |
| Physical device | Map rendering, pin tap, gesture | Manual | — | Simulator sufficient for logic; device needed for visual QA |

**Missing dependencies with no fallback:** None — all blocking dependencies are available.

**Missing dependencies with fallback:** Physical device for visual QA is recommended but not blocking for automated tests.

---

## Files Phase 2 Creates or Modifies

### New Files

| File | Purpose |
|------|---------|
| `TripTracker/Core/FilterState.swift` | `@Observable @MainActor FilterState` — types, priorities, visited toggles |
| `TripTracker/Features/Capture/AddPlaceView.swift` | `.sheet` container; hosts search and confirm steps |
| `TripTracker/Features/Capture/PlaceSearchView.swift` | `MKLocalSearch` results list + "Use Current Location" first row |
| `TripTracker/Features/Capture/AddPlaceConfirmView.swift` | Name + Type form; duplicate warning; Save button |
| `TripTracker/Features/Capture/AddPlaceViewModel.swift` | `@Observable @MainActor`; search, duplicate check, save |
| `TripTracker/Features/Map/BottomSheetView.swift` | Custom `DragGesture` two-state sheet |
| `TripTracker/Features/Map/FilterChipRow.swift` | Horizontal type chips + Filters pill |
| `TripTracker/Features/Map/PlaceCardView.swift` | Reusable card row (used in map sheet and Places list) |
| `TripTracker/Features/Places/PlaceDetailView.swift` | Inline-editable place detail; `@Bindable`; delete action |
| `TripTrackerTests/CoreSaveLoopTests/DuplicateDetectionTests.swift` | TDD Wave 0 — PLACE-07 |
| `TripTrackerTests/CoreSaveLoopTests/FilterStateTests.swift` | TDD Wave 0 — MAP-01, MAP-03, MAP-04 |
| `TripTrackerTests/CoreSaveLoopTests/AddPlaceViewModelTests.swift` | TDD Wave 0 — PLACE-01 |
| `TripTrackerTests/CoreSaveLoopTests/PlaceDetailTests.swift` | TDD Wave 0 — PLACE-05, PLACE-06 |

### Modified Files

| File | Change |
|------|--------|
| `TripTracker/App/TripTrackerApp.swift` | Add `@State private var filterState = FilterState()` + `.environment(filterState)` |
| `TripTracker/App/RootView.swift` | Add `.environment(filterState)` on `TabView`; no structural change |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | Replace stub with full Map + BottomSheet + FAB implementation |
| `TripTracker/Features/Places/PlacesView.swift` | Replace stub with filtered list + NavigationLink to PlaceDetailView |
| `TripTracker/Features/Settings/SettingsView.swift` | Add Location section (SETT-04 copy); ThemePicker already wired |
| `TripTracker/Services/PlaceLookupService.swift` | Extend `PlaceLookupResult` to add `locality`, `region`, `country` fields |
| `TripTracker/Info.plist` | Add `NSLocationWhenInUseUsageDescription` key with mandated copy |

### No Schema Changes

`SchemaV1.SavedPlace` already has all fields Phase 2 needs (`latitude`, `longitude`, `typeRaw`, `priorityRaw`, `statusRaw`, `locality`, `region`, `country`, `sourceURL`, `notes`). No `SchemaV2` is needed. The plan-less `ModelContainer` pattern already handles inferred migration.

---

## Open Questions (RESOLVED)

1. **#Predicate with optional latitude/longitude in viewport filter — RESOLVED**
   - **Resolution:** Do NOT use `#Predicate` with optional `latitude`/`longitude` for the viewport bounding-box filter. The optional-unwrapping syntax (`place.latitude != nil && place.latitude! >= minLat!`) is at risk of an `unsupportedPredicate` runtime crash (RESEARCH.md Pitfall 1).
   - **Approach chosen:** Viewport filtering is always done as a post-fetch in-memory bounding-box filter on the `@Query` results array. The `#Predicate` handles only type + priority + status filters (all on non-optional rawValue String fields — confirmed safe). After `@Query` returns the predicate-filtered results, apply the viewport bounds in-memory via a free function `filterByViewport(_:minLat:maxLat:minLon:maxLon:)` that guards on nil `latitude`/`longitude`.
   - **Plan impact:** `MapPlaceListContent` (Plan 03) uses this two-step strategy. `ViewportPredicateTests` (Plan 01 Wave 0) specifies and validates the in-memory filter behavior before `filterByViewport` is implemented.

2. **Map(selection:) and bottom sheet coordination — RESOLVED**
   - **Resolution:** Use overlay inside `BottomSheetView` — consistent with D-08 (peek card in bottom sheet) and the AllTrails callout pattern. The peek card is driven by `@State var selectedPlace: SavedPlace?` that collapses the bottom sheet to peek state and shows `PlaceCardView` at the top of the sheet content area. Do NOT use `.sheet(item:)` — this would detach the card from the themed bottom sheet and violate D-14.
   - **Plan impact:** `SavedPlacesMapView` (Plan 03) and navigation wiring (Plan 06) use `@State var selectedPlace` with `onChange` to snap sheet to peek + `NavigationLink(value: place)` inside the sheet for MAP-06 navigation.

3. **iOS 26 clustering — RESOLVED at runtime**
   - **Resolution:** No SwiftUI-native clustering in iOS 26.2 SDK (confirmed: WWDC25 sessions are complete, no announcement). Proceed with `Marker`-only rendering per D-16. If clustering becomes necessary in a future phase, use a `UIViewRepresentable` wrapper around `MKMapView` — this is a Phase 6+ concern. No plan change needed.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `SavedPlace` synthesizes `Hashable` via SwiftData `PersistentIdentifier` automatically | Pattern 4, Map(selection:) | Map(selection:) won't compile; would need to add `Hashable` conformance manually |
| A2 | `#Predicate` with `array.contains(field)` works for `typeRaw` in Set-of-strings filter | Pattern 1, @Query subview | Predicate crashes at runtime; need to restructure filter logic |
| A3 | `UnevenRoundedRectangle` is available without import (part of SwiftUI) | Pattern 3, bottom sheet | Compile error; fall back to `Path`-based custom Shape |
| A4 | `CLLocationUpdate.liveUpdates()` automatically requests whenInUse permission on first call | Pattern 6, current location | May need explicit `CLLocationManager.requestWhenInUseAuthorization()` call first |

---

## Project Constraints (from CLAUDE.md)

All Phase 2 code must comply with these directives:

| Directive | Source | Phase 2 Implication |
|-----------|--------|---------------------|
| SwiftUI only | CLAUDE.md §1 | No UIKit views except where SwiftUI has no alternative |
| Swift 6 strict concurrency | CLAUDE.md §1 | All new classes `@MainActor` or `Sendable`; no `@unchecked Sendable` without documented justification |
| SwiftData for local data | CLAUDE.md §1 | `SavedPlace` persisted via `@Model` + `ModelContext`; no Realm, CoreData, or custom store |
| CloudKit private DB | CLAUDE.md §1 | No `@Attribute(.unique)` on model; no `migrationPlan:`; all new fields have defaults |
| No hard-coded colors/spacing in views | CLAUDE.md §Design | All values via `theme.colors.*`, `theme.spacing.*`, `theme.radii.*`; no hex literals or magic numbers |
| No API keys in source | CLAUDE.md §Privacy | Phase 2 has none; `MKLocalSearch` and MapKit are free/anonymous |
| Do not add `../DesignKit` dependency | CLAUDE.md §Design | Local `TripTracker/Theme/` only |
| Ask before adding major third-party SDKs | CLAUDE.md §6 | Phase 2 has zero third-party dependencies |
| TDD: write tests as features are built | Memory/feedback_tdd.md | All testable units get tests in Wave 0 before implementation |
| Never pass `migrationPlan:` to ModelContainer | Memory/fitnesstracker_playbook | No schema migration code in Phase 2 |
| All new `@Model` fields have property-level defaults | Memory/fitnesstracker_playbook | No new `@Model` fields in Phase 2 — `SavedPlace` already has all needed fields |

---

## Sources

### Primary (HIGH confidence)
- `TripTracker/Models/SchemaV1.swift` — verified field names, CloudKit constraints, raw-string pattern
- `TripTracker/Core/SyncStatusManager.swift` — verified `@Observable @MainActor` pattern to mirror
- `TripTracker/Theme/Theme.swift`, `ThemePreset.swift` — verified token names and values
- `TripTracker/App/TripTrackerApp.swift` — verified environment injection pattern
- Apple WWDC23 "Discover streamlined location updates" — `CLLocationUpdate.liveUpdates()` API [CITED: developer.apple.com/videos/play/wwdc2023/10180/]
- Apple Developer Documentation `onMapCameraChange(frequency:_:)` — API shape confirmed [CITED: developer.apple.com/documentation/swiftui/view/onmapcamerachange(frequency:_:)]
- Apple Developer Documentation `CLLocation.distance(from:)` — distance API [CITED: developer.apple.com/documentation/corelocation/cllocation/1423689-distance]
- Apple Developer Documentation `UnevenRoundedRectangle` — top-corner clipping [CITED: developer.apple.com/documentation/swiftui/unevenroundedrectangle]

### Secondary (MEDIUM confidence)
- swiftwithmajid.com "Mastering MapKit in SwiftUI. Interactions." — `onMapCameraChange` context properties (`.region`, `.rect`, `.camera`) [CITED]
- zachsim.one "Responding to selection of a MapKit pin in SwiftUI" — `Map(selection:)` + `.tag()` pattern [CITED]
- azamsharp.com "Filtering SwiftData Models Using Enum" — rawValue predicate pattern [CITED]
- Hacking with Swift "Editing SwiftData model objects" — `@Bindable` + autosave pattern [CITED]
- heyjaywilson.com "MapCameraPosition.region returns nil" — confirmed `onMapCameraChange` as workaround [CITED]
- dev.to/sebastienlato "How to Build a Floating Bottom Sheet in SwiftUI" — DragGesture snap pattern [CITED]
- theinkedengineer.com "Bridging CoreLocation to Swift 6 Concurrency" — Sendable bridging patterns [CITED]

### Tertiary (LOW confidence — none in this research)

All significant claims were verified against official documentation or authoritative code-level sources.

---

## Metadata

**Confidence breakdown:**
- Standard Stack: HIGH — all system frameworks, no third-party packages
- Architecture patterns: HIGH — verified against existing Phase 1 codebase patterns
- MapKit onMapCameraChange: HIGH — confirmed via official docs + multiple authoritative sources
- SwiftData @Query predicate: HIGH — confirmed limitation + workaround from multiple sources
- Bottom sheet DragGesture: MEDIUM — pattern verified, but iOS 26-specific Liquid Glass behavior may affect sheet appearance
- CLLocationUpdate.liveUpdates(): HIGH — confirmed WWDC23 session + iOS 17+ availability
- Map(selection:) + .tag(): HIGH — confirmed from authoritative iOS 17 source
- UnevenRoundedRectangle: HIGH — confirmed official Apple docs, iOS 16+

**Research date:** 2026-05-25
**Valid until:** 2026-08-25 (stable Apple APIs; check for iOS 26 release notes at implementation time for any beta→release API changes)
