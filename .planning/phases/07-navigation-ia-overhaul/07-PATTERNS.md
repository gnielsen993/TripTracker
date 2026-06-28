# Phase 7: Navigation & IA Overhaul - Pattern Map

**Mapped:** 2026-06-28
**Files analyzed:** 8 (5 modified, 1 deleted, 2 new test files + 3 new inline components)
**Analogs found:** 8 / 8

---

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|-------------------|------|-----------|----------------|---------------|
| `TripTracker/App/RootView.swift` (modify) | app root / coordinator | event-driven (tab switch closures) | itself (existing) | exact |
| `TripTracker/Features/Home/HomeView.swift` (DELETE) | placeholder view | — | — | n/a — delete |
| `TripTracker/Features/Map/SavedPlacesMapView.swift` (modify) | feature view / overlay host | request-response (camera events) | itself (existing) | exact |
| `TripTracker/Features/Map/BottomSheetView.swift` (modify) | shared UI component | event-driven (drag gesture) | itself (existing) | exact |
| `TripTracker/Features/Tracking/TrackingView.swift` (modify) | feature view | event-driven (@Query reactive) | `SavedPlacesMapView.swift` | role-match |
| `QuickActionPill` (inline private struct in `SavedPlacesMapView`) | UI component / button group | request-response | existing FAB block (lines 143–158) + `TrackingTabButton` (lines 222–252) | role-match |
| `RegionHeaderOverlay` (inline private struct in `SavedPlacesMapView`) | UI component / overlay | request-response | `SyncStatusBanner` overlay in `RootView` (lines 49–53) + `StatChipView` token pattern | role-match |
| `PassportEmptyState` (inline private struct in `TrackingView`) | UI component / empty state | event-driven (@Query condition) | `PlannerView.emptyState` (lines 64–98) | exact |
| `regionLabel()` (file-level free function in `SavedPlacesMapView`) | pure utility function | transform | `filterByViewport()` (lines 35–53) | exact |
| `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` (new) | unit test | transform | `ViewportPredicateTests.swift` | exact |
| `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` (new) | unit test | transform | `StatsComputationTests.swift` | exact |

---

## Pattern Assignments

### `RootView.swift` — tab surgery + selectedTab binding

**Analog:** itself (lines 1–133)

**Existing imports pattern** (lines 1–8):
```swift
import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(SyncStatusManager.self) private var syncStatusManager
    @Environment(FilterState.self) private var filterState
    @Environment(ImportQueueManager.self) private var importQueueManager
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
```

**Theme resolution pattern** (line 22):
```swift
let theme = themeManager.theme(for: systemScheme)
```
Theme is resolved once at the top of `body` and passed via `.environment(\.theme, theme)` (line 43). All child views inherit it through `@Environment(\.theme)`.

**TabView tint pattern** (lines 23, 42–43):
```swift
TabView {
    // tab views here
}
.tint(theme.colors.accent)
.environment(\.theme, theme)
```

**New: selectedTab state + binding** — add alongside existing `@State private var pendingImportURL`:
```swift
@State private var selectedTab: Int = 0   // NEW for D-06 pill and D-09 empty state CTA
```
Then change `TabView {` to `TabView(selection: $selectedTab) {` and add `.tag(N)` to each tab. No `@SceneStorage` — intentionally absent per RESEARCH.md.

**Tab entry pattern to replicate** (lines 24–41 — use this exact `.tabItem { Label(...) }` shape):
```swift
SavedPlacesMapView(
    onPlanAdventure: { selectedTab = 3 }
)
.tabItem { Label("Map", systemImage: "map") }
.tag(0)
```

**Overlay pattern for status banner** (lines 49–53 — the same modifier shape used for `RegionHeaderOverlay`):
```swift
.overlay(alignment: .top) {
    if syncStatusManager.status != nil {
        SyncStatusBanner()
    }
}
```

---

### `SavedPlacesMapView.swift` — add RegionHeaderOverlay, QuickActionPill, remove FAB

**Analog:** itself (lines 1–253)

**Theme access pattern** (line 59):
```swift
@Environment(\.theme) private var theme
```
Every new component in this file (RegionHeaderOverlay, QuickActionPill) reads theme the same way.

**visibleRegion state + camera change pattern** (lines 66, 95–97):
```swift
@State private var visibleRegion: MKCoordinateRegion? = nil
// ...
.onMapCameraChange(frequency: .onEnd) { context in
    visibleRegion = context.region
}
```
`RegionHeaderOverlay` consumes `visibleRegion` as a let-binding computed value (see `regionLabel()` below). No additional `@State` needed — `visibleRegion` already exists.

**ZStack layer ordering** (lines 76–178):
```swift
ZStack(alignment: .bottom) {
    Map(...).ignoresSafeArea(.all)    // Layer 1
    BottomSheetView(state: $sheetState) { ... }  // Layer 2
}
.overlay(alignment: .bottomTrailing) {  // Layer 3: FAB (to be replaced)
    Button { ... }
        .padding(.bottom, 216)
}
```
The pill inherits this exact overlay placement: replace `.overlay(alignment: .bottomTrailing)` with `.overlay(alignment: .bottom)`. The `RegionHeaderOverlay` adds a second overlay: `.overlay(alignment: .top)` on the same ZStack, before `.overlay(alignment: .bottom)`.

**FAB pattern being replaced** (lines 143–158 — the pill copies the same offset constant):
```swift
.overlay(alignment: .bottomTrailing) {
    Button {
        isAddingPlace = true
    } label: {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(theme.colors.background)
            .frame(width: 56, height: 56)
            .background(theme.colors.accent)
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
    }
    .accessibilityLabel("Add Place")
    .padding(.trailing, theme.spacing.l)
    .padding(.bottom, 216) // 200pt peek height + 16pt gap
}
```
The pill replaces this entire block. The `216` bottom padding constant is preserved exactly.

**sheet(isPresented:) pattern for Add Place** (lines 160–162):
```swift
.sheet(isPresented: $isAddingPlace) {
    AddPlaceView()
}
```
The pill's "Save place" button sets `isAddingPlace = true` — same `@State` variable, no new sheet needed.

**onChange + spring animation pattern** (lines 164–169):
```swift
.onChange(of: selectedPlace) { _, newValue in
    if newValue != nil {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            sheetState = .peek
        }
    }
}
```
New `withAnimation` calls (e.g., for region header crossfade) use the same spring signature or `.easeInOut(duration: 0.2)` per UI-SPEC. Always guard with `reduceMotion` when adding new animations.

---

### `QuickActionPill` (private struct inside `SavedPlacesMapView.swift`)

**Analog 1:** existing FAB block in `SavedPlacesMapView.swift` (lines 143–158) — for placement, shadow, and `.accessibilityLabel` shape.

**Analog 2:** `TrackingTabButton` in `TrackingView.swift` (lines 222–252) — for the icon-above-label button layout and theme-token usage pattern:

```swift
// TrackingView.swift lines 231–249 — copy this button layout into pill buttons
Button(action: action) {
    VStack(spacing: theme.spacing.xs) {
        Image(systemName: systemImage)
            .font(.system(size: 20, weight: .medium))   // pill spec: size 20 weight medium
        Text(label)
            .font(theme.typography.caption)
    }
    .foregroundStyle(theme.colors.textSecondary)
    .frame(maxWidth: .infinity)
    .padding(.vertical, theme.spacing.s)
}
.buttonStyle(.plain)
.frame(minHeight: 44)
```

**Analog 3:** `PlannerView.emptyState` CTA button (lines 82–93) — for Capsule shape + `theme.colors.surface` background pattern:
```swift
// PlannerView.swift lines 82–93
Button { ... } label: {
    Text("Plan a Trip")
        .font(.system(.body, design: .rounded, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.vertical, theme.spacing.m)
        .padding(.horizontal, theme.spacing.xl)
        .background(theme.colors.accent)
        .clipShape(Capsule())
}
```
The pill bar itself uses `Capsule()` with `theme.colors.surface.opacity(0.92)` fill + `theme.colors.border` stroke — analogous to the `BottomSheetView` surface/border combination (lines 77–96).

**Reduce Motion pattern** (from `BottomSheetView.swift` line 26 and `TrackingView.swift` line 43):
```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
```
Guard all custom animations with `reduceMotion ? .none : .easeInOut(duration: 0.1)`.

**Accessibility pattern** (from `SavedPlacesMapView.swift` line 155):
```swift
.accessibilityLabel("Save place")
// one per pill button, per UI-SPEC copy contract
```

---

### `RegionHeaderOverlay` (private struct inside `SavedPlacesMapView.swift`)

**Analog 1:** `SyncStatusBanner` overlay in `RootView.swift` (lines 49–53) — for `.overlay(alignment: .top)` placement shape.

**Analog 2:** `StatChipView.swift` (lines 14–36) — exact token usage pattern for a small floating UI element:
```swift
// StatChipView.swift lines 21–35 — copy padding + background + radii pattern
VStack(spacing: theme.spacing.xs) {
    Text("\(value)")
        .font(theme.typography.headline)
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
```
The region header uses `theme.colors.surface.opacity(0.85)` (per UI-SPEC — NOT `surfaceElevated`, NOT `.ultraThinMaterial`) with `theme.radii.md` capsule, `.padding(theme.spacing.l)` horizontal, `.padding(theme.spacing.m)` vertical. Text is `theme.typography.headline` + `theme.colors.textPrimary` for region name, `theme.colors.textSecondary` for count — matching the stat chip's two-tier color pattern.

**Conditional display pattern** (from `MapPlaceListContent.body` lines 233–245):
```swift
// Show nothing (return nil / use `if let`) when region is indeterminate
if let label = regionLabel(for: allPlaces, visibleRegion: visibleRegion) {
    RegionHeaderOverlay(name: label.name, count: label.count)
}
```

**Reduce Motion + animation pattern** (from `TrackingView.swift` lines 122, 161):
```swift
withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) {
    // update region label state
}
```

---

### `regionLabel()` (file-level free function in `SavedPlacesMapView.swift`)

**Analog:** `filterByViewport()` in `SavedPlacesMapView.swift` (lines 35–53) — same file-level free-function pattern, same `@testable import` accessibility contract, same `[SavedPlace]` + bounding-box parameter signature.

```swift
// filterByViewport — exact pattern to replicate for regionLabel
func filterByViewport(
    _ places: [SavedPlace],
    minLat: Double,
    maxLat: Double,
    minLon: Double,
    maxLon: Double
) -> [SavedPlace] {
    places.filter { place in
        guard let lat = place.latitude, let lon = place.longitude else { return false }
        // ...
    }
}
```

`regionLabel()` follows the same convention:
- File-level (not nested inside a struct) so tests can call it via `@testable import TripTracker`
- Pure function: takes `[SavedPlace]` + `MKCoordinateRegion?`, returns `(name: String, count: Int)?`
- Uses `filterByViewport()` internally — no duplication of the bounding-box math
- DocComment format mirrors the `filterByViewport` DocComment (lines 23–33)

---

### `BottomSheetView.swift` — add `bottomInset` parameter

**Analog:** itself (lines 21–107). The change is purely additive — one new stored property and one arithmetic modification.

**Full existing struct signature** (lines 21–28):
```swift
struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    @ViewBuilder var content: () -> Content

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
```

**Existing targetOffset formula** (lines 33–38):
```swift
GeometryReader { geometry in
    let screenHeight = geometry.size.height
    let peekHeight = screenHeight * peekFraction       // 0.25
    let fullHeight = screenHeight * fullFraction       // 0.80
    let currentHeight = state == .peek ? peekHeight : fullHeight
    let targetOffset = screenHeight - currentHeight + dragOffset
```

**Additive change — insert after `@Binding var state`**:
```swift
var bottomInset: CGFloat = 0    // NEW: caller supplies tab bar + safe area height; 0 = existing behavior
```
**Additive change — modify line 38 only**:
```swift
let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset
```
No other lines change. The DragGesture block (lines 47–72), the `VStack` layout, `.background`, `.clipShape`, `.overlay`, `.offset`, `.animation` modifiers are all untouched.

---

### `TrackingView.swift` — Passport rename + D-08 fix + PassportEmptyState

**Analog:** `SavedPlacesMapView.swift` (lines 57–253) — same ZStack-with-BottomSheetView structure, same `@Environment(\.theme)` access pattern, same `NavigationStack` + `.toolbarVisibility(.hidden)` toolbar pattern.

**Existing theme + environment access** (lines 41–43):
```swift
@Environment(\.theme) private var theme
@Environment(\.modelContext) private var modelContext
@Environment(\.accessibilityReduceMotion) private var reduceMotion
```
All three are already present — no new `@Environment` declarations needed.

**Existing @Query pattern** (lines 51–57 — drives empty state condition):
```swift
@Query(filter: #Predicate<SavedPlace> { $0.statusRaw == "visited" })
private var visitedPlaces: [SavedPlace]

@Query(filter: #Predicate<NationalPark> { $0.isVisited == true })
private var visitedParks: [NationalPark]

@Query(filter: #Predicate<Trail> { $0.isCompleted == true })
private var completedTrails: [Trail]
```
`PassportEmptyState` condition: `visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty`.

**Existing ZStack body structure** (lines 60–165 — GeometryReader wraps this):
```swift
ZStack(alignment: .bottom) {
    TrackingMapView(...)
        .ignoresSafeArea(.all)                    // Layer 0

    BottomSheetView(state: $sheetState) { ... }   // Layer 1
}
.toolbarVisibility(.hidden, for: .navigationBar)
.task { ... }
.onChange(of: ...) { ... }
```
D-08 fix: wrap the `ZStack` (not the `.task`/`.onChange` modifiers) in `GeometryReader { geo in ... }`:
```swift
var body: some View {
    GeometryReader { geo in
        ZStack(alignment: .bottom) {
            TrackingMapView(...).ignoresSafeArea(.all)
            BottomSheetView(
                state: $sheetState,
                bottomInset: 49 + geo.safeAreaInsets.bottom
            ) { ... }
        }
    }
    .toolbarVisibility(.hidden, for: .navigationBar)
    .task { ... }          // OUTSIDE GeometryReader
    .onChange(of: ...) { ... }  // OUTSIDE GeometryReader
}
```
The `GeometryReader` must be the outermost wrapper so it reports correct safe area insets (not zeroed out by `.ignoresSafeArea(.all)` on the child — see RESEARCH.md Pitfall 1).

**Existing `withAnimation` pattern** (lines 122, 132):
```swift
withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) {
    selectedTab = .parks
}
```
The empty-state ↔ data-state transition uses `.easeInOut(duration: 0.25)` with same guard.

---

### `PassportEmptyState` (private struct inside `TrackingView.swift`)

**Analog:** `PlannerView.emptyState` computed property (lines 64–98) — exact same empty-state layout pattern:

```swift
// PlannerView.swift lines 64–98 — copy this VStack structure
private var emptyState: some View {
    VStack(spacing: theme.spacing.l) {
        Image(systemName: "map")
            .font(.system(size: 52))
            .foregroundStyle(theme.colors.textTertiary)

        VStack(spacing: theme.spacing.s) {
            Text("No trips yet")
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textPrimary)

            Text("Generate a day trip...")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.xl)
        }

        Button { ... } label: {
            Text("Plan a Trip")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
                .frame(minWidth: 180)
                .padding(.vertical, theme.spacing.m)
                .padding(.horizontal, theme.spacing.xl)
                .background(theme.colors.accent)
                .clipShape(Capsule())
        }
        .accessibilityLabel("Plan a Trip")
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(theme.colors.background)
}
```

`PassportEmptyState` adapts this pattern with UI-SPEC values:
- Icon: `globe.americas` at `.system(size: 40)`, `theme.colors.accentMuted` (not `textTertiary`)
- Heading: `theme.typography.headline` + `theme.colors.textPrimary` (not `title`)
- Body: `theme.typography.body` + `theme.colors.textSecondary`
- CTA: text-only button (no Capsule pill), `theme.colors.accent`, `theme.typography.callout` semibold — per UI-SPEC
- Spacing: `theme.spacing.m` between elements, `theme.spacing.xl` horizontal padding
- The CTA calls `onMarkVisited: () -> Void` closure passed in from `TrackingView` (which calls `switchToPlaces()`)

**`StatChipView.accessibilityLabel` pattern** (line 34) — reuse for `PassportEmptyState` CTA:
```swift
.accessibilityLabel("Mark a place visited")
```

---

### `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` (new)

**Analog:** `ViewportPredicateTests.swift` (lines 1–44) — exact test file structure, exact `@testable import` + `import Testing` header, exact `makeContainer()` helper, exact `@Test func` naming convention, exact `#expect` assertion style.

```swift
// ViewportPredicateTests.swift lines 1–12 — copy exactly
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct ViewportPredicateTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    @Test func nilLatitudeExcludedFromViewport() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // ... insert, save, fetch, call free function, #expect
    }
}
```

`RegionHeaderTests` uses the same shape: struct name `RegionHeaderTests`, `makeContainer()` helper, `@Test func` + throws + sync (no `async` needed — `regionLabel()` is synchronous), `#expect(result == ...)`.

Test cases to cover per RESEARCH.md validation table:
1. `regionLabelReturnsNilWithNoPlaces` — empty array → nil
2. `regionLabelReturnsNilWhenRegionIndeterminate` — two equal-count regions → nil (majority rule fails)
3. `regionLabelReturnsMajorityRegionAndCount` — 3 Utah pins + 1 Colorado pin → ("Utah", 4)
4. `regionLabelReturnsNilForEmptyViewport` — all pins outside bounding box → nil

---

### `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` (new)

**Analog:** `StatsComputationTests.swift` (lines 1–74) — for files that test pure arithmetic/computation logic without SwiftData, use this lighter shape: `import Foundation` + `import Testing` + `@testable import TripTracker` (no `SwiftData` import needed if the test is purely arithmetic).

```swift
// StatsComputationTests.swift lines 1–17 — copy header pattern
import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct StatsComputationTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    @Test func countsVisitedPlacesStatesCountries() async throws {
        // ...
        #expect(stats.placesVisited == 3)
    }
}
```

`BottomSheetInsetTests` is even simpler — pure math, no SwiftData container needed. Just `import Testing` + `@testable import TripTracker`. Test that `bottomInset` is subtracted correctly from `targetOffset` by constructing concrete inputs and checking the arithmetic directly.

---

## Shared Patterns

### Theme Access
**Source:** Every feature view in the codebase.
**Pattern:** `@Environment(\.theme) private var theme` — declared as the first `@Environment` after `@State` properties, before any logic.
**Apply to:** `QuickActionPill`, `RegionHeaderOverlay`, `PassportEmptyState`, `TrackingTabButton` (already present).
**Never:** `Color.black`, `Color.white`, hex literals, raw `CGFloat` spacing values, `.ultraThinMaterial`.

### Reduce Motion Guard
**Source:** `BottomSheetView.swift` line 26, `TrackingView.swift` line 43.
**Pattern:**
```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
// ...
withAnimation(reduceMotion ? .none : .easeInOut(duration: 0.2)) { ... }
```
**Apply to:** `RegionHeaderOverlay` text crossfade, `PassportEmptyState` empty↔data transition, `QuickActionPill` press highlight. Already present in `BottomSheetView` and `TrackingView`.

### Accessibility Labels
**Source:** `SavedPlacesMapView.swift` line 155, `StatChipView.swift` line 34, `PlannerView.swift` line 94.
**Pattern:** `.accessibilityLabel("Verb noun")` on every interactive element and every icon-only display element. UI-SPEC copy contract defines the exact strings.
**Apply to:** All three pill buttons, region header overlay, empty state CTA.

### Spring Animation Constant
**Source:** `SavedPlacesMapView.swift` line 166, `BottomSheetView.swift` line 66.
**Pattern:** `.spring(response: 0.4, dampingFraction: 0.85)` — used for sheet state changes. `.easeInOut(duration: 0.2)` for secondary transitions. Never use default `.animation(.default)`.

### BottomSheetView Call Site Pattern
**Source:** `SavedPlacesMapView.swift` line 100, `TrackingView.swift` line 74.

Map tab (unchanged — `bottomInset` defaults to 0):
```swift
BottomSheetView(state: $sheetState) {
    VStack(spacing: 0) { ... }
}
```

Passport tab (new `bottomInset` parameter):
```swift
BottomSheetView(state: $sheetState, bottomInset: 49 + geo.safeAreaInsets.bottom) {
    VStack(spacing: 0) { ... }
}
```

### SwiftData @Query with #Predicate
**Source:** `TrackingView.swift` lines 51–57, `MapPlaceListContent.init` lines 196–212.
**Pattern:** Raw string predicates over enum predicates — `$0.statusRaw == "visited"` not `$0.status == .visited`. Already established; no change needed for Phase 7 (all @Query arrays already exist in `TrackingView`).

### Test Container Setup
**Source:** `ViewportPredicateTests.swift` lines 8–11.
**Apply to:** `RegionHeaderTests.swift` (same schema version required — `SchemaV4.models`).
```swift
private func makeContainer() throws -> ModelContainer {
    let schema = Schema(SchemaV4.models)
    let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    return try ModelContainer(for: schema, configurations: [config])
}
```

---

## No Analog Found

None. All new components have direct analogs in the codebase.

---

## Metadata

**Analog search scope:** `TripTracker/App/`, `TripTracker/Features/Map/`, `TripTracker/Features/Tracking/`, `TripTracker/Features/Planner/`, `TripTracker/Theme/`, `TripTrackerTests/CoreSaveLoopTests/`, `TripTrackerTests/TrackingTests/`
**Files read:** 11 source files + 2 test files
**Pattern extraction date:** 2026-06-28
