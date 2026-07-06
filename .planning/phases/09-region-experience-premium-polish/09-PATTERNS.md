# Phase 9: Region Experience & Premium Polish — Pattern Map

**Mapped:** 2026-07-05
**Files analyzed:** 14 new/modified files
**Analogs found:** 14 / 14

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/Core/FilterState.swift` | store | event-driven | `TripTracker/Core/FilterState.swift` (self) | self — extend |
| `TripTracker/Features/Map/RegionChipRail.swift` | component | request-response | `TripTracker/Features/Map/FilterChipRow.swift` | exact role+flow |
| `TripTracker/Features/Map/ClusterAnnotationView.swift` | component | request-response | `TripTracker/Features/Map/FilterChipRow.swift` TypeChip subview | role-match |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` | component | request-response | `TripTracker/Features/Map/SavedPlacesMapView.swift` (self) | self — extend |
| `TripTracker/Features/Places/PlacesView.swift` | component | CRUD | `TripTracker/Features/Places/PlacesView.swift` (self) | self — extend |
| `TripTracker/Shared/CelebrationOverlay.swift` | component | event-driven | `TripTracker/Features/Tracking/TrackingView.swift` (Reduce Motion pattern) | role-match |
| `TripTracker/Features/Places/PlaceDetailView.swift` | component | CRUD | `TripTracker/Features/Tracking/ParkDetailSheet.swift` | role-match (mark-visited) |
| `TripTracker/Features/Tracking/ParkDetailSheet.swift` | component | event-driven | `TripTracker/Features/Tracking/ParkDetailSheet.swift` (self) | self — extend |
| `TripTracker/Features/Tracking/TrailDetailSheet.swift` | component | event-driven | `TripTracker/Features/Tracking/ParkDetailSheet.swift` | exact role+flow |
| `TripTracker/Features/Planner/MultiDaySetupView.swift` | component | CRUD | `TripTracker/Features/Planner/ItineraryDraftView.swift` | role-match (token sweep target) |
| `TripTracker/Features/Planner/ItineraryDraftView.swift` | component | CRUD | self | self — token sweep |
| `TripTracker/Features/Planner/PlannerView.swift` | component | CRUD | self | self — token sweep |
| `TripTracker/Core/ClusterEngine.swift` (new grid cluster) | utility | transform | `TripTracker/Core/ClusterEngine.swift` (existing trip k-means) | exact role (pure free function pattern) |
| `TripTrackerTests/…/RegionBrowserTests.swift` + `ClusterBubbleTests.swift` + `PlacesSearchTests.swift` + `CelebrationTests.swift` | test | CRUD | `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` | exact test pattern |

---

## Pattern Assignments

### `TripTracker/Core/FilterState.swift` — extend existing store

**Analog:** self (current file)

**Full existing file** (`TripTracker/Core/FilterState.swift` lines 1–57):
```swift
//  Shared session-only filter state for the Map and Places tabs.
//  Injected via .environment() at app root.
//  Intentionally has NO @AppStorage or UserDefaults backing.
//  Filters reset on each session; they are tab-navigation-level UI state.

import Observation

@Observable
@MainActor
final class FilterState {

    var selectedTypes: Set<PlaceType> = []
    var selectedPriorities: Set<PlacePriority> = []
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

**Phase 9 additions — copy this exact shape:**
```swift
// Phase 9 additions — append to FilterState body:

// MARK: - Region & Search (Phase 9)

/// Active region chip selection. Session-scoped: resets to nil every launch.
/// Written by RegionChipRail; read by SavedPlacesMapView and PlacesView.
var regionFilter: CanonicalRegion? = nil

/// Live search text from PlacesView .searchable modifier.
/// Session-scoped. Empty string means "no search active".
var searchText: String = ""

// Update hasActiveFilters to include the new properties:
var hasActiveFilters: Bool {
    !selectedTypes.isEmpty || !selectedPriorities.isEmpty
        || !showVisited || !showUnvisited
        || regionFilter != nil || !searchText.isEmpty
}

// Update clearAll() to reset the new properties:
func clearAll() {
    selectedTypes = []
    selectedPriorities = []
    showVisited = true
    showUnvisited = true
    regionFilter = nil
    searchText = ""
}
```

**New value type — add to same file or a new `CanonicalRegion.swift` in Core/:**
```swift
/// Value type carrying a resolved region identity for chip selection and camera jump.
/// stateCode is the USPS 2-letter code (e.g. "UT"); countryCode is ISO 3166-1 alpha-2.
/// displayName is the human-readable chip label derived via RegionCatalog.
struct CanonicalRegion: Equatable, Sendable {
    let displayName: String   // "Utah"
    let stateCode: String?    // "UT" — nil for non-US countries
    let countryCode: String?  // "US"
}
```

---

### `TripTracker/Features/Map/RegionChipRail.swift` — new component

**Analog:** `TripTracker/Features/Map/FilterChipRow.swift`

**Imports pattern** (FilterChipRow.swift lines 1–11):
```swift
import SwiftUI
// (no MapKit, no SwiftData — chip rail is pure UI + FilterState mutation)
```

**Environment injection pattern** (FilterChipRow.swift lines 14–17):
```swift
struct FilterChipRow: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @State private var showFilters: Bool = false
```

**Horizontal scrolling chip rail pattern** (FilterChipRow.swift lines 22–70):
```swift
ScrollView(.horizontal, showsIndicators: false) {
    HStack(spacing: theme.spacing.s) {
        ForEach(PlaceType.allCases, id: \.self) { type in
            TypeChip(
                type: type,
                isSelected: filterState.selectedTypes.contains(type),
                theme: theme
            ) {
                // toggle logic
            }
        }
    }
    .padding(.horizontal, theme.spacing.xl)
    .padding(.vertical, theme.spacing.s)
}
```

**Chip selected/unselected styling pattern** (FilterChipRow.swift lines 178–203, TypeChip body):
```swift
// Active state = accentMuted fill + accent stroke 1.5pt
// Inactive state = surface fill + border stroke 1pt
RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
    .fill(isSelected ? theme.colors.accentMuted : theme.colors.surface)
    .overlay(
        RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
            .strokeBorder(
                isSelected ? theme.colors.accent : theme.colors.border,
                lineWidth: isSelected ? 1.5 : 1
            )
    )
```

**RegionChipRail-specific additions — chip derivation pattern** (from RESEARCH.md Pattern 2):
```swift
// Chip derivation: post-@Query in-memory pass. Never inside #Predicate.
// @Query private var allPlaces: [SavedPlace]
private func deriveChips(from places: [SavedPlace]) -> [CanonicalRegion] {
    var seen = Set<String>()
    var chips: [CanonicalRegion] = []
    for place in places {
        if let code = place.stateCode, !code.isEmpty,
           let name = RegionCatalog.geoJSONStateName(forCode: code) {
            if seen.insert("state:\(code)").inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: code, countryCode: "US"))
            }
        } else if let code = place.countryCode, !code.isEmpty, code != "US",
                  let name = RegionCatalog.geoJSONCountryName(forCode: code) {
            if seen.insert("country:\(code)").inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: nil, countryCode: code))
            }
        }
        // nil-code places: not shown as chips (D-02)
    }
    return chips.sorted { $0.displayName < $1.displayName }
}
```

**Dismissible active-filter pill pattern** (from RESEARCH.md Code Examples + FilterChipRow styling):
```swift
// Shown on both Map and Places tabs when regionFilter != nil
if let active = filterState.regionFilter {
    HStack(spacing: theme.spacing.xs) {
        Image(systemName: "mappin.and.ellipse")
            .font(theme.typography.caption)
        Text(active.displayName)
            .font(theme.typography.caption)
        Button { filterState.regionFilter = nil } label: {
            Image(systemName: "xmark.circle.fill")
                .font(theme.typography.caption)
        }
    }
    .foregroundStyle(theme.colors.accent)
    .padding(.horizontal, theme.spacing.m)
    .padding(.vertical, theme.spacing.xs)
    .background(
        Capsule().fill(theme.colors.accentMuted)
            .overlay(Capsule().strokeBorder(theme.colors.accent, lineWidth: 1))
    )
}
```

---

### `TripTracker/Features/Map/ClusterAnnotationView.swift` — new component

**Analog:** `TripTracker/Features/Map/FilterChipRow.swift` TypeChip private subview (same self-contained themed view pattern)

**View shape pattern** — copy from TypeChip structure (FilterChipRow.swift lines 170–204):
```swift
// Self-contained view that takes data as let properties, reads theme from environment.
// No FilterState dependency — cluster data is passed in from SavedPlacesMapView.
private struct TypeChip: View {
    let type: PlaceType
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: theme.spacing.xs) { ... }
            .background(
                RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                    .fill(...)
                    .overlay(...)
            )
        }
        .buttonStyle(.plain)
    }
}
```

**ClusterAnnotationView-specific shape:**
```swift
// Receives count and a tap action. No @Query, no FilterState.
// The themed bubble displays the count. Tap calls onTap (zoom action).
// Used ONLY inside Annotation { ClusterAnnotationView(...) } in the Map's low-zoom branch.
struct ClusterAnnotationView: View {
    let count: Int
    let onTap: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle()
                    .fill(theme.colors.accent)
                    .frame(width: 44, height: 44)
                Text("\(count)")
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.background)
            }
        }
        .buttonStyle(.plain)
    }
}
```

---

### `TripTracker/Features/Map/SavedPlacesMapView.swift` — extend existing

**Analog:** self (current file)

**Existing cluster-aware rendering pattern to add** — zoom-threshold branch inside `Map { ForEach }` body. Critical: the branch is mutually exclusive — only one of Marker pins or Annotation cluster bubbles is rendered at a time (D-05, Pitfall 2 in RESEARCH.md).

**onMapCameraChange hook pattern** (SavedPlacesMapView.swift lines 172–174):
```swift
.onMapCameraChange(frequency: .onEnd) { context in
    visibleRegion = context.region
    // Phase 9: cluster recompute hangs here (D-07)
    // clusters = computeClusters(allPlaces, in: context.region)
}
```

**RegionHeaderOverlay floating pattern** (SavedPlacesMapView.swift lines 226–233):
```swift
.overlay(alignment: .top) {
    if let label = regionLabel(for: allPlaces, visibleRegion: visibleRegion) {
        RegionHeaderOverlay(name: label.name, count: label.count)
            .padding(.top, theme.spacing.l)
            .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: visibleRegion?.center.latitude)
    }
}
// Phase 9: RegionChipRail stacks below RegionHeaderOverlay in the same .overlay(alignment: .top)
```

**Camera jump pattern** (from RESEARCH.md Code Examples, mirrors existing `cameraPosition = .region(...)` usage at SavedPlacesMapView line 133):
```swift
// Existing pattern for cameraPosition writes:
@State private var cameraPosition: MapCameraPosition = .automatic

// Phase 9 camera jump on chip tap:
if let region = cameraRegion(for: placesForChip) {
    withAnimation { cameraPosition = .region(region) }
}
```

**Cluster state storage** (mirrors existing `@State private var visibleRegion` pattern):
```swift
// Store computed clusters in @State; recompute only in onMapCameraChange.onEnd (D-07 / Pitfall 5)
private let clusterZoomThreshold: CLLocationDegrees = 10.0
@State private var clusters: [PlaceCluster] = []
```

---

### `TripTracker/Features/Places/PlacesView.swift` — extend existing

**Analog:** self (current file)

**FilteredPlaceListContent init pattern — capture before #Predicate** (PlacesView.swift lines 95–113):
```swift
private struct FilteredPlaceListContent: View {
    @Query private var places: [SavedPlace]

    init(filterState: FilterState) {
        // CRITICAL: capture all FilterState values as local constants before entering #Predicate.
        // #Predicate cannot capture @Observable properties directly (Pitfall 3).
        let typeRaws = filterState.selectedTypes.map(\.rawValue)
        let priorityRaws = filterState.selectedPriorities.map(\.rawValue)
        let showVisited = filterState.showVisited
        let showUnvisited = filterState.showUnvisited
        // Phase 9 additions — capture before predicate:
        // let regionStateCode = filterState.regionFilter?.stateCode
        // let regionCountryCode = filterState.regionFilter?.countryCode
        // let searchText = filterState.searchText.trimmingCharacters(in: .whitespaces)
        // let hasSearch = !searchText.isEmpty

        _places = Query(filter: #Predicate<SavedPlace> { place in
            (typeRaws.isEmpty || typeRaws.contains(place.typeRaw))
                && (priorityRaws.isEmpty || priorityRaws.contains(place.priorityRaw))
                && (showVisited ? true : place.statusRaw != "visited")
                && (showUnvisited ? true : place.statusRaw == "visited")
            // Phase 9 additions — AND semantics (D-12):
            // && (regionStateCode == nil || place.stateCode == regionStateCode)
            // && (regionCountryCode == nil || place.countryCode == regionCountryCode)
            // && (!hasSearch
            //     || place.name.localizedStandardContains(searchText)
            //     || (place.region != nil && place.region!.localizedStandardContains(searchText))
            //     || (place.locality != nil && place.locality!.localizedStandardContains(searchText)))
        }, sort: \.name)
    }
```

**CRITICAL: Optional String in #Predicate** — never `place.region.localizedStandardContains(text)` on `String?`. Use the guarded force-unwrap pattern (RESEARCH.md Pitfall 1):
```swift
// CORRECT: guard nil before force-unwrap (safe — guarded in same expression)
(place.region != nil && place.region!.localizedStandardContains(searchText))
// WRONG — does not compile in #Predicate:
// place.region?.localizedStandardContains(searchText) == true
```

**List scrollContentBackground pattern** (PlacesView.swift lines 140–144):
```swift
.scrollContentBackground(.hidden)
.background(theme.colors.background)
.listStyle(.plain)
// .searchable attaches to the NavigationStack in PlacesView.body, not to the List
```

**Region-grouped sections pattern** (from RESEARCH.md Pattern 5):
```swift
// Post-@Query in-memory grouping — never inside #Predicate
private var groupedPlaces: [(sectionTitle: String, places: [SavedPlace])] {
    let grouped = Dictionary(grouping: places) { place -> String in
        if let r = place.region, !r.isEmpty { return r }
        if let code = place.stateCode,
           let name = RegionCatalog.geoJSONStateName(forCode: code) { return name }
        return "Unsorted"
    }
    return grouped.map { (sectionTitle: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
        .sorted { $0.sectionTitle < $1.sectionTitle }
}
```

**.searchable attachment pattern** (from PlaceSearchView existing List + RESEARCH.md Code Examples):
```swift
// Attach .searchable to the NavigationStack in PlacesView.body (not to the List).
// PlacesView already has a NavigationStack with a navigation title — correct placement.
.searchable(
    text: $filterState.searchText,   // bind to @Bindable filterState
    placement: .navigationBarDrawer(displayMode: .always),
    prompt: "Search places"
)
.tint(theme.colors.accent)
// Then on the List:
.scrollContentBackground(.hidden)
.background(theme.colors.background)
```

**@Bindable pattern for @Observable in views** (mirrors TrackingView line 128: `Toggle("All parks", isOn: $viewModel.showAllParks)`):
```swift
// To bind to FilterState properties from a view body:
@Bindable var fs = filterState  // local @Bindable wrapping the @Environment value
// Then: .searchable(text: $fs.searchText, ...)
```

---

### `TripTracker/Shared/CelebrationOverlay.swift` — new component

**Analog:** `TripTracker/Features/Tracking/TrackingView.swift` (Reduce Motion guard pattern)

**Reduce Motion guard pattern** (TrackingView.swift lines 54, 157, 176, 214–215):
```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion

// Usage pattern throughout TrackingView:
.animation(reduceMotion ? .none : .easeInOut(duration: 0.25), value: someValue)
withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) { ... }
```

**Spring animation pattern** (SavedPlacesMapView.swift line 257):
```swift
withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
    sheetState = .peek
}
// Phase 9 celebration spring (D-13):
// .animation(reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.6), value: isPresented)
```

**Overlay structure pattern** (SavedPlacesMapView.swift lines 226–233 — `.overlay` floating element):
```swift
.overlay(alignment: .top) {
    if condition {
        SomeView()
            .padding(.top, theme.spacing.l)
    }
}
// CelebrationOverlay: fullscreen overlay, not alignment-constrained
self.overlay {
    if isPresented.wrappedValue {
        ZStack { ... }
            .sensoryFeedback(.success, trigger: isPresented.wrappedValue)
    }
}
```

**Token rule for overlay scrim** — DO NOT use `Color.black.opacity(0.35)`. Use theme token (RESEARCH.md anti-pattern, also see token sweep):
```swift
// WRONG (hard-coded color — token sweep target):
Color.black.opacity(0.35).ignoresSafeArea()
// CORRECT — use theme token:
theme.colors.textPrimary.opacity(0.35).ignoresSafeArea()
// Or add overlayScrim token to ThemeColors if the planner decides it.
```

**Auto-dismiss with .task pattern** (ParkDetailSheet.swift line 60 uses `park.isVisited = true` + SwiftData autosave as the closest pattern; .task is established in TrackingView.swift lines 225–253):
```swift
// Auto-dismiss after 2.5 seconds using .task on the overlay view
.task {
    try? await Task.sleep(for: .seconds(2.5))
    isPresented.wrappedValue = false
}
```

**Milestone detection pattern** (from RESEARCH.md Pattern 6 / Pitfall 4 — snapshot BEFORE mutation):
```swift
// Called at mark-visited time in PlaceDetailView, ParkDetailSheet, TrailDetailSheet, ItineraryDraftView.
// CRITICAL: capture before mutation (Pitfall 4).
let codesBefore = Set(visitedPlaces.compactMap(\.stateCode).filter { !$0.isEmpty })
markVisited(place)   // mutates @Model
let isNewState = place.stateCode.map { !codesBefore.contains($0) } ?? false
// If isNewState: trigger full stamp overlay with Passport-bridge message.
// If not: trigger inline spring animation only.
```

---

### `TripTracker/Features/Places/PlaceDetailView.swift` — extend existing (mark-visited celebration)

**Analog:** `TripTracker/Features/Tracking/ParkDetailSheet.swift`

**Mark-visited surface pattern** (ParkDetailSheet.swift lines 55–60):
```swift
if !park.isVisited {
    Button {
        park.isVisited = true
        park.visitedAt = .now
        // Phase 9: add milestone detection + trigger CelebrationOverlay here
    } label: {
        Text("Mark as Visited")
            ...
    }
}
```

**@State trigger for overlay** — follows the `@State private var sheetState: SheetState` pattern in TrackingView/SavedPlacesMapView:
```swift
@State private var showCelebration: Bool = false
@State private var celebrationMessage: String = ""
// Trigger:
showCelebration = true
celebrationMessage = isNewState ? "Utah added to your Passport" : "Visited!"
```

---

### `TripTracker/Features/Tracking/ParkDetailSheet.swift` / `TrailDetailSheet.swift` — extend existing

**Analog:** `TripTracker/Features/Tracking/ParkDetailSheet.swift` (self / cross-analog)

Same mark-visited surface pattern as PlaceDetailView above. These files receive the same CelebrationOverlay addition. The milestone check for parks is "first visit to this specific park" (always milestone — `isVisited` going from false to true for a National Park is milestone-tier per D-13). For trails, the inline spring only (not milestone-tier per D-13).

---

### Grid Cluster Engine — new free functions

**Analog:** `TripTracker/Core/ClusterEngine.swift` (existing trip k-means cluster engine)

**File header pattern** (ClusterEngine.swift lines 1–20):
```swift
//
//  ClusterEngine.swift (existing) — trip planning k-means clustering
//  The new grid cluster engine for map density signal follows the same pattern:
//  - Pure free functions at file level (accessible via @testable import)
//  - No SwiftData @Model mutation
//  - Foundation + CoreLocation imports only (no MapKit in the pure logic)
//

import Foundation
import CoreLocation
```

**Public entry point with guard pattern** (ClusterEngine.swift lines 40–87):
```swift
func clusterPlaces(
    _ places: [SavedPlace],
    intoDayCount numDays: Int,
    mustInclude: [SavedPlace]
) -> [[SavedPlace]] {
    guard numDays > 0, !places.isEmpty else { return [] }
    let validPlaces = places.filter { $0.coordinate != nil }
    guard !validPlaces.isEmpty else { return Array(repeating: [], count: numDays) }
    ...
}
```

**New grid cluster free function shape** (from RESEARCH.md Pattern 3):
```swift
// Pure function — no MapKit dependency in the logic itself.
// MKCoordinateRegion is passed in but only its numeric span/center are read.
struct PlaceCluster {
    let center: CLLocationCoordinate2D
    let count: Int
    let boundingRegion: MKCoordinateRegion  // for zoom-into on tap (D-06)
}

func computeClusters(
    _ places: [SavedPlace],
    in region: MKCoordinateRegion,
    gridSize: Int = 5
) -> [PlaceCluster] {
    // 1. Filter to places inside visible region bounds
    // 2. Assign each place to a grid cell via floor division of lat/lon by cell span
    // 3. Group by cell key → cluster
    // 4. Compute centroid + bounding region for each cluster
    // 5. Return only clusters with count > 1 (singletons stay as Marker)
}
```

**Haversine helper pattern** (ClusterEngine.swift uses `haversineMeters` as a private file-level helper — same convention for any distance helpers in the new cluster file):
```swift
// Keep private file-level. Named haversineMeters in ClusterEngine.swift.
private func haversineMeters(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> CLLocationDegrees { ... }
```

---

### `TripTracker/Features/Places/PlacesView.swift` — import onboarding tip card (P2-5)

**Analog:** `TripTracker/Features/Places/PlacesView.swift` empty-state branch (self)

**@AppStorage first-launch flag pattern** (RESEARCH.md Pattern 7 — first use in project):
```swift
// Place the key as a static constant to prevent collision (Pitfall 7)
// Location: FilterState or a new AppStorageKeys enum. Example:
enum AppStorageKeys {
    static let hasSeenImportTip = "hasSeenImportTip"
}

// In PlacesView:
@AppStorage(AppStorageKeys.hasSeenImportTip) private var hasSeenImportTip: Bool = false
```

**Empty-state injection pattern** (PlacesView.swift lines 29–54):
```swift
if allPlaces.isEmpty {
    VStack(spacing: theme.spacing.l) {
        Image(systemName: "mappin.and.ellipse")
            .font(.system(size: 48))   // icon-size — acceptable with comment per RESEARCH.md A3
            .foregroundStyle(theme.colors.textTertiary)
        Text("No places saved yet")
            .font(theme.typography.headline)
            ...
        // Phase 9: inject tip card here when !hasSeenImportTip
        if !hasSeenImportTip {
            ImportTipCard { hasSeenImportTip = true }
        }
    }
}
```

**ImportTipCard view shape** — follows EmptyFilterState private subview pattern (PlacesView.swift lines 150–176):
```swift
private struct ImportTipCard: View {
    let onDismiss: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.m) {
            // TikTok/share-sheet import education content
            ...
            Button("Got it", action: onDismiss)
                .font(theme.typography.callout)
                .foregroundStyle(theme.colors.accent)
        }
        .padding(theme.spacing.l)
        .background(
            RoundedRectangle(cornerRadius: theme.radii.lg, style: .continuous)
                .fill(theme.colors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.radii.lg, style: .continuous)
                        .strokeBorder(theme.colors.border, lineWidth: 1)
                )
        )
        .padding(.horizontal, theme.spacing.xl)
    }
}
```

---

### Token sweep targets — Planner + Map + Capture files

**Analog:** `TripTracker/Features/Planner/ItineraryDraftView.swift` lines 298, 302 (violation) → theme token replacement

**Violation pattern to replace** (ItineraryDraftView.swift lines 296–309):
```swift
// CURRENT (violation):
.tint(.white)
...
.foregroundStyle(.white)

// REPLACEMENT — use theme.colors.background on accent-filled buttons:
.tint(theme.colors.background)
...
.foregroundStyle(theme.colors.background)
```

**Same replacement applies at:** `TripDetailView.swift` lines 162, 166; `MultiDaySetupView.swift` lines 389, 393; `PlannerView.swift` line 90.

**Color.black.opacity scrim violation** (MultiDaySetupView.swift line 419, DayTripSetupView.swift line 144):
```swift
// CURRENT (violation):
Color.black.opacity(0.3)

// REPLACEMENT:
theme.colors.textPrimary.opacity(0.3)
// Or define an overlayScrim token in ThemeColors if this pattern recurs.
```

**Font token replacement pattern** (TripDetailView.swift line 349):
```swift
// CURRENT (violation):
.font(.system(size: 12, weight: .bold))

// REPLACEMENT — use existing ThemeTypography token:
.font(theme.typography.caption)   // for 12–14pt semantic text
.font(theme.typography.body)      // for 16pt semantic text
.font(theme.typography.title)     // for 18–20pt semantic text
.font(theme.typography.headline)  // for headers
```

**Icon-size acceptable pattern** (PlacesView.swift lines 33, 157 — `.font(.system(size: 48))`):
```swift
// 48pt SF Symbol icons in empty states — acceptable with comment (RESEARCH.md A3).
// Mark with: // intentional icon size — no semantic text token applies
Image(systemName: "mappin.and.ellipse")
    .font(.system(size: 48)) // intentional icon size
    .foregroundStyle(theme.colors.textTertiary)
// OR add ThemeSpacing.iconLarge: CGFloat = 48 if planner chooses a token.
```

**Font violations by file (exact lines from RESEARCH.md Token Violation Inventory):**

| File | Line(s) | Current | Replacement |
|------|---------|---------|-------------|
| `TripDetailView.swift` | 349 | `.font(.system(size: 12, weight: .bold))` | `theme.typography.caption` |
| `MultiDaySetupView.swift` | 339 | `.font(.system(size: 20))` | `theme.typography.title` |
| `MultiDaySetupView.swift` | 342 | `.font(.system(size: 16))` | `theme.typography.body` |
| `PlannerView.swift` | 70 | `.font(.system(size: 52))` | icon-size comment or new `iconHero` token |
| `Components/DaySection.swift` | 94 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `Components/ItineraryStopRow.swift` | 46 | `.font(.system(size: 16))` | `theme.typography.body` |
| `Components/TripCardView.swift` | 32 | `.font(.system(size: 20))` | `theme.typography.title` |
| `AddPlaceConfirmView.swift` | 244 | `.font(.system(size: 14, weight: .regular))` | `theme.typography.caption` |
| `ImportConfirmView.swift` | 171, 213, 463 | `.font(.system(size: 13/12/14))` | `theme.typography.caption` |
| `PlaceDetailView.swift` | 251 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `Map/SavedPlacesMapView.swift` | 352 | `.font(.system(size: 20, weight: .medium))` | `theme.typography.title` |
| `Map/FilterChipRow.swift` | 47, 181 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `Tracking/TrailsListView.swift` | 98 | `.font(.system(size: 18))` | `theme.typography.headline` |
| `Map/PlaceCardView.swift` | 18 | `.font(.system(size: 20))` | `theme.typography.title` |

---

### Test files — `RegionBrowserTests`, `ClusterBubbleTests`, `PlacesSearchTests`, `CelebrationTests`

**Analog:** `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` (closest match: tests a file-level free function with in-memory SwiftData container)
Also: `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` (tests free mutation functions with in-memory container)

**Test file header pattern** (RegionHeaderTests.swift lines 1–8):
```swift
import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct RegionBrowserTests {  // or ClusterBubbleTests, PlacesSearchTests, CelebrationTests
```

**In-memory container helper** (RegionHeaderTests.swift lines 9–14 / MarkVisitedTests.swift lines 21–25):
```swift
// CRITICAL: use SchemaV4.models — cross-version mismatch crashes on fetch (MEMORY)
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

**Test function shape** (MarkVisitedTests.swift lines 28–41):
```swift
@Test func deriveChipsReturnsSortedCanonicalRegions() async throws {
    let container = try makeContainer()
    let context = ModelContext(container)
    // insert SavedPlace objects with stateCode set
    let p1 = SavedPlace(name: "Zion")
    p1.stateCode = "UT"
    context.insert(p1)
    try context.save()
    let places = try context.fetch(FetchDescriptor<SavedPlace>())
    // call the file-level free function under test
    let chips = deriveChips(from: places)
    #expect(chips.first?.displayName == "Utah")
    #expect(chips.first?.stateCode == "UT")
}
```

**Test for pure functions without SwiftData** (ClusterEngine.swift functions tested in MultiDayClusteringTests without container — use same pattern):
```swift
// For computeClusters (pure function — no @Model needed):
@Test func computeClustersGroupsNearbyPlaces() {
    // Build SavedPlace stubs with coordinate set — no context needed for pure computation
    let p1 = SavedPlace(name: "A", latitude: 37.3, longitude: -112.9)
    let p2 = SavedPlace(name: "B", latitude: 37.4, longitude: -112.8)
    let region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.35, longitude: -112.85),
        span: MKCoordinateSpan(latitudeDelta: 15.0, longitudeDelta: 15.0)
    )
    let clusters = computeClusters([p1, p2], in: region, gridSize: 5)
    #expect(clusters.count == 1)
    #expect(clusters.first?.count == 2)
}
```

---

## Shared Patterns

### Theme environment injection
**Source:** Every feature view in the codebase
**Apply to:** All new views — RegionChipRail, ClusterAnnotationView, CelebrationOverlay, ImportTipCard
```swift
@Environment(\.theme) private var theme
```

### FilterState environment injection
**Source:** `TripTracker/Features/Map/FilterChipRow.swift` line 15 / `PlacesView.swift` line 18
**Apply to:** RegionChipRail, any dismissible pill view
```swift
@Environment(FilterState.self) private var filterState
```

### Reduce Motion guard
**Source:** `TripTracker/Features/Tracking/TrackingView.swift` lines 54, 157, 214–215; `SavedPlacesMapView.swift` line 231
**Apply to:** CelebrationOverlay, RegionChipRail appearance animation, any new animated view
```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
// Usage:
.animation(reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.6), value: trigger)
// Crossfade fallback for Reduce Motion (D-15):
.animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(...), value: trigger)
```

### FilterState value capture before #Predicate
**Source:** `TripTracker/Features/Places/PlacesView.swift` lines 103–113 / `SavedPlacesMapView.swift` lines 418–428
**Apply to:** FilteredPlaceListContent init whenever new FilterState properties are added
```swift
// Must capture ALL needed values as local constants BEFORE constructing Query(filter: #Predicate)
let typeRaws = filterState.selectedTypes.map(\.rawValue)
// ... then use typeRaws inside #Predicate, never filterState.selectedTypes directly
```

### @Observable class mutation with @Bindable
**Source:** `TripTracker/Features/Map/FilterChipRow.swift` line 20
**Apply to:** Any view body that needs to write to FilterState properties via binding
```swift
@Bindable var fs = filterState  // wraps the @Environment value for two-way binding
```

### Token-only colors and fonts in feature views
**Source:** `TripTracker/Theme/Theme.swift` — ThemeColors, ThemeTypography, ThemeSpacing, ThemeRadii
**Apply to:** All new views; all files in token sweep
```swift
// Colors: theme.colors.{background, surface, surfaceElevated, border, textPrimary,
//           textSecondary, textTertiary, accent, accentMuted, success, warning, danger}
// Typography: theme.typography.{largeTitle, title, headline, body, callout, caption}
// Spacing: theme.spacing.{xs:4, s:8, m:12, l:16, xl:24, xxl:32}
// Radii: theme.radii.{sm:6, md:12, lg:18, pill:999}
// NEVER: Color.red, .white, .black (foreground/fill), hard-coded font sizes for text
```

### SwiftData in-memory test container
**Source:** `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` lines 9–14
**Apply to:** All four new test files (RegionBrowserTests, ClusterBubbleTests, PlacesSearchTests, CelebrationTests)
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)   // CRITICAL: SchemaV4, not SchemaV1/2/3
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

---

## No Analog Found

All files have close codebase analogs. No new frameworks or patterns without precedent.

| File | Note |
|------|------|
| `CelebrationOverlay.swift` — `.sensoryFeedback(.success, trigger:)` | First haptic use in project. API is standard SwiftUI 17+; no codebase analog. Follow RESEARCH.md Pattern 6 exactly. Verify API label against Xcode autocomplete at implementation (RESEARCH.md A1). |
| `@AppStorage` first-launch flag | First `@AppStorage` use in project. API is well-established iOS 14+; follow RESEARCH.md Pattern 7. Define key as a static constant to prevent collision (RESEARCH.md Pitfall 7). |

---

## Metadata

**Analog search scope:** `TripTracker/` (all Swift feature, core, theme, service files); `TripTrackerTests/` (all test files)
**Files read:** 16 source files + 2 test files
**Pattern extraction date:** 2026-07-05
