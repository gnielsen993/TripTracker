# Phase 7: Navigation & IA Overhaul - Research

**Researched:** 2026-06-28
**Domain:** SwiftUI navigation / tab structure / custom bottom sheet / iOS 26
**Confidence:** HIGH

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- D-01: Final tab lineup is 5 tabs, Map first: `Map · Places · Passport · Planner · Settings`.
- D-02: Delete the Home tab entirely — `HomeView` is a dead `ContentUnavailableView` placeholder and is removed, not repurposed.
- D-03: The saved-places map (`SavedPlacesMapView`) becomes the hero / first tab.
- D-04: Keep the Places list as its own tab (not folded into the Map). 5 tabs, not 4.
- D-05: Add a region-aware header overlay on the hero map that updates as the user pans — "Southern Utah · 8 saved here". Source from visible map region + saved pins within it.
- D-06: Quick actions live in a floating pill bar near the bottom of the hero (above the tab bar): at minimum Save place and Plan adventure, plus Import if it fits. This replaces the single Add-Place FAB currently on `SavedPlacesMapView` — do not ship both.
- D-07: Rename "Tracking" → "Passport" consistently: tab label, navigation titles, code/comments where user-facing. Name is LOCKED.
- D-08: Fix the stuck/off-screen bottom sheet (BUG). On the Passport tab the shared `BottomSheetView` rests off-screen — only the top edge shows. Target: rests at a clearly-visible tall peek above the tab bar, showing stat chips plus a "Swipe up for parks & trails" hint.
- D-09: Guided empty state when the user has no visited places/parks/trails: globe plus a clear card — "Mark places, parks, and trails visited to fill your Passport" — with a shortcut to do so.

### Claude's Discretion
- Exact pill styling, icon set, and animation (within theme tokens + Reduce Motion).
- Passport tab SF Symbol choice.
- Precise "tall peek" height fraction and the exact safe-area/tab-bar fix for D-08.
- Region-name resolution approach for D-05 — researcher to recommend; prefer reusing pins' stored region data over new geocoding calls if accurate enough.

### Deferred Ideas (OUT OF SCOPE)
- Composed home screen (map hero + scrollable sections: recent saves, active trip) — rejected.
- Demo/sample fill preview on an empty Passport — deferred in favor of simpler guided empty state.
- Floating-pill vs FAB elsewhere — only the hero gets the pill this phase.
</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| NAV-01 | Launching the app lands on the saved-places map as the first tab; Home tab removed, no dead tab remains. | Tab reorder: make `SavedPlacesMapView` the first view in the `TabView` body; delete `HomeView` tab entry and file. No `@SceneStorage` needed — system defaults to first tab. |
| NAV-02 | Quick actions (Save place, Plan adventure) are reachable directly from the hero screen. | New `QuickActionPill` overlay on `SavedPlacesMapView`; wires to existing `AddPlaceView` sheet and `PlannerView` tab. FAB removed. |
| NAV-03 | The "Tracking" tab is renamed consistently to the chosen name everywhere. | String replacements in `RootView.swift` tabItem label, `TrackingView.swift` comments/titles, any UI-visible string. No schema change. |
| NAV-04 | The renamed tab's bottom sheet can be grabbed from peek and dragged to full; stats, parks, and trails are reachable. | D-08 fix: pass `bottomInset` to `BottomSheetView` in `TrackingView`; calculated from tab bar + safe area height. |
| NAV-05 | With no visited data, the renamed tab shows a clear empty state explaining how to mark places, parks, and trails visited. | `PassportEmptyState` view shown when all three `@Query` arrays are empty; CTA navigates to Places tab. |
</phase_requirements>

---

## Summary

This phase is a **presentation and navigation refactor** — no schema changes, no new product capabilities. The entire change surface is: one file deletion (`HomeView.swift`), one file edit (`RootView.swift`), one significant edit to `SavedPlacesMapView.swift` (new overlay components, FAB replaced by pill), and one significant edit to `TrackingView.swift` (rename, D-08 bug fix, empty state). `BottomSheetView.swift` receives a minimal additive parameter (`bottomInset`).

The highest-risk item is the D-08 bottom-sheet bug. Reading the actual code makes the root cause unambiguous (see below). The fix is a single additive parameter — it does not require rewriting or forking the sheet component.

The D-05 region header uses already-stored `SavedPlace.region` data and the existing `onMapCameraChange(frequency: .onEnd)` signal. No new geocoding call is needed or recommended.

**Primary recommendation:** Implement in four task groups — (1) tab surgery in `RootView`, (2) hero screen additions on `SavedPlacesMapView`, (3) Passport rename + D-08 fix in `TrackingView`, (4) Passport empty state. Keep each group independently committable.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Tab structure / order | App (`RootView.swift`) | — | `TabView` is the single edit point per CONTEXT.md |
| Hero quick actions (pill) | Feature: Map (`SavedPlacesMapView`) | App (`RootView`) for import sheet trigger | Pill lives in the map hero overlay; import wires through existing `RootView` import sheet infrastructure |
| Region header overlay | Feature: Map (`SavedPlacesMapView`) | Models (`SavedPlace.region`) | Reads stored `.region` field from already-queried `allPlaces` |
| Passport rename | Feature: Tracking (`TrackingView`) + App (`RootView`) | — | Tab label in `RootView`; view titles/comments in `TrackingView` |
| D-08 sheet fix | Feature: Tracking (`TrackingView`) + Shared (`BottomSheetView`) | — | `TrackingView` passes bottom inset; `BottomSheetView` gets one additive param |
| Passport empty state | Feature: Tracking (`TrackingView`) | — | Reads existing `@Query` arrays; shows `PassportEmptyState` subview |

---

## Standard Stack

This phase installs **no new packages**. All implementation uses existing project dependencies.

| Technology | Version | Purpose | Source |
|------------|---------|---------|--------|
| SwiftUI `TabView` | iOS 26 | Tab structure | Existing; `RootView.swift` |
| SwiftUI `ZStack` overlay | iOS 26 | Pill + region header overlays | Pattern already used on map |
| `onMapCameraChange(frequency: .onEnd)` | iOS 17+ | Camera change signal for region header | Already used in `SavedPlacesMapView.swift` line 95 |
| `@Query` SwiftData | iOS 17+ | Drives empty state condition | Already used in `TrackingView.swift` lines 51–57 |
| `GeometryReader` | iOS 13+ | Tab bar height measurement for D-08 fix | Used inside `BottomSheetView.swift` |
| `@Environment(\.safeAreaInsets)` | iOS 14+ | Bottom safe area for D-08 fix | Standard SwiftUI |
| SF Symbols | 7 (iOS 26) | Tab icons, pill icons | Existing |

### Package Legitimacy Audit

No external packages are installed in this phase.

**Packages removed due to slopcheck:** none (no packages to check)
**Packages flagged as suspicious:** none

---

## D-08 Root Cause Diagnosis (The Sheet Bug)

**This is the most important finding in this document. Ground every plan task in this analysis.**

### How `BottomSheetView` Computes Its Position

`BottomSheetView.swift` lines 33–38:

```swift
GeometryReader { geometry in
    let screenHeight = geometry.size.height
    let peekHeight = screenHeight * peekFraction       // 0.25
    let fullHeight = screenHeight * fullFraction       // 0.80
    let currentHeight = state == .peek ? peekHeight : fullHeight
    let targetOffset = screenHeight - currentHeight + dragOffset
```

`targetOffset` positions the sheet from the **top** of the coordinate space measured by `GeometryReader`. The sheet shows its top edge at `y = targetOffset`. When in peek state: `offset = screenHeight - (screenHeight * 0.25) = screenHeight * 0.75` — the sheet fills the bottom 25% of whatever space `GeometryReader` measures.

The `.frame(maxHeight: .infinity, alignment: .bottom)` + `.offset(y: targetOffset)` combination means the sheet anchors at the bottom of the geometry reader's frame. **The sheet works correctly as long as `geometry.size.height` equals the visible screen height above the tab bar.**

### Why It Breaks on Passport (`TrackingView`) but Not Map (`SavedPlacesMapView`)

`TrackingView.swift` line 71:
```swift
TrackingMapView(...)
    .ignoresSafeArea(.all)
```

`TrackingView.swift` line 166:
```swift
.toolbarVisibility(.hidden, for: .navigationBar)
```

`SavedPlacesMapView.swift` wraps everything in a `NavigationStack`. The map inside uses `.ignoresSafeArea(.all)`, but the `BottomSheetView` sits **inside** the `NavigationStack`'s layout system, which clips its geometry to the safe layout area (minus nav bar, plus tab bar).

`TrackingView` has **no `NavigationStack` wrapper**. The `ZStack` sits directly inside the tab view cell. With `.ignoresSafeArea(.all)` on the `TrackingMapView`, the `GeometryReader` inside `BottomSheetView` measures the **full device screen height** — including the tab bar (~83pt on standard iPhone) and the bottom safe area (~34pt on notched iPhones). That extra ~117pt causes `targetOffset` to be ~117pt too large, pushing the sheet that far below the visible area. Only the top edge peeks above the tab bar.

**Concrete numbers (iPhone 16 Pro):**
- Device screen height: 932pt
- Tab bar + safe area at bottom: ~117pt
- `BottomSheetView` sees `geometry.size.height ≈ 932` instead of `≈ 815`
- Peek offset should be `815 * 0.75 = 611` but is computed as `932 * 0.75 = 699`
- Sheet rests ~88pt too low (mostly below the tab bar)

### The Fix: `bottomInset` Parameter

Add a `bottomInset: CGFloat = 0` parameter to `BottomSheetView`. Subtract it from `targetOffset`:

```swift
// BottomSheetView.swift — additive change only
struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    var bottomInset: CGFloat = 0           // NEW: caller supplies tab bar + safe area height
    @ViewBuilder var content: () -> Content
    // ...
    let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset   // MODIFIED
```

In `TrackingView.swift`, supply the inset:

```swift
// TrackingView.swift — pass the correct bottom inset
BottomSheetView(state: $sheetState, bottomInset: tabBarHeight + bottomSafeArea) {
    // ...
}
```

Read `tabBarHeight` and `bottomSafeArea` from a `GeometryReader` at the `ZStack` level or from `@Environment(\.safeAreaInsets)`. The tab bar on a standard iPhone with iOS 26 is approximately 49pt chrome + 34pt safe area = 83pt total. Use `@Environment(\.safeAreaInsets).bottom` for the safe area component; use a hardcoded approximate (49pt) or a `GeometryReader` measurement for the tab bar chrome.

**Recommended approach:** Wrap the `ZStack` in a `GeometryReader` in `TrackingView`. The `geometry.safeAreaInsets.bottom` gives the bottom safe area. The tab bar chrome height is stable at 49pt on all current iPhones (it does not vary by Dynamic Type). Use `49 + geometry.safeAreaInsets.bottom` as `bottomInset`. This is simpler than attempting to read the tab bar height dynamically via UIKit.

`SavedPlacesMapView` calls `BottomSheetView(state: $sheetState)` — the default `bottomInset: 0` leaves its behavior unchanged.

### "Tall Peek" Resting Fraction

The current `peekFraction = 0.25` is hardcoded inside `BottomSheetView`. With the `bottomInset` fix applied, the sheet will rest at 25% of the *corrected* height — which, on a standard iPhone, is approximately 204pt above the tab bar. That is enough to show the stat chips row (about 60pt) plus the hint text. **No change to `peekFraction` is recommended.** The UI-SPEC spec of "unchanged 0.25" is confirmed correct once the offset calculation is fixed.

---

## D-05 Region Header: Stored Data vs Geocoding

### What `SavedPlace` Already Stores

`SchemaV4.SavedPlace` (SchemaV4.swift lines 52–54):
```swift
var region: String?       // US state / administrative region (e.g. "Utah")
var country: String?      // Country (e.g. "United States")
```

These fields are populated at save time (from MKPlacemark / geocoding / manual entry). They are already present on every placed pin.

### What the Map Camera Provides

`SavedPlacesMapView.swift` line 95:
```swift
.onMapCameraChange(frequency: .onEnd) { context in
    visibleRegion = context.region
}
```

`context.region` is an `MKCoordinateRegion` (center + span). The view also has `@Query private var allPlaces: [SavedPlace]` (line 61) which is the full place set already loaded in memory.

### Recommendation: Use Stored `.region` Field (No New Geocoding)

CONTEXT.md explicitly prefers reusing stored pin data. This is the correct call for three reasons:

1. **The data is already in memory.** `allPlaces` is already `@Query`-loaded in `SavedPlacesMapView`. Filtering by the current `visibleRegion` bounding box uses the same `filterByViewport` helper that already exists as a file-level free function.
2. **Geocoding adds latency and a network call.** `onMapCameraChange` fires on camera settle. Triggering a `MKGeocodingRequest` (or even `MKLocalSearch`) adds 100–500ms of async work plus a potential failure mode. The stored `.region` string is synchronous.
3. **Accuracy is sufficient.** The stored `region` field is set at capture time from `MKPlacemark.administrativeArea`. This is exactly the string the user already sees on the pin's detail view. It matches what the user expects the region name to be.

**Algorithm for the region header (pure, synchronous, no new API):**

```swift
// Given: allPlaces: [SavedPlace], visibleRegion: MKCoordinateRegion?
func regionLabel(for places: [SavedPlace], visibleRegion: MKCoordinateRegion?) -> (name: String, count: Int)? {
    guard let region = visibleRegion else { return nil }
    let minLat = region.center.latitude - region.span.latitudeDelta / 2
    let maxLat = region.center.latitude + region.span.latitudeDelta / 2
    let minLon = region.center.longitude - region.span.longitudeDelta / 2
    let maxLon = region.center.longitude + region.span.longitudeDelta / 2
    let visible = filterByViewport(places, minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon)
    guard !visible.isEmpty else { return nil }
    // Find plurality region name
    let regionCounts = Dictionary(grouping: visible.compactMap { $0.region }) { $0 }
        .mapValues { $0.count }
    guard let topRegion = regionCounts.max(by: { $0.value < $1.value })?.key else { return nil }
    // Only show header if plurality is unambiguous (> half of visible pins)
    let topCount = regionCounts[topRegion]!
    guard topCount * 2 >= visible.count else { return nil }   // Majority rule
    return (name: topRegion, count: visible.count)
}
```

UI-SPEC specifies: hide when region is indeterminate (pins span multiple regions). The majority-rule guard above implements this. Return `nil` → overlay hidden.

**Debounce:** `onMapCameraChange(frequency: .onEnd)` already debounces by waiting for camera to stop moving. No additional debounce needed. The calculation is O(n) in-memory and completes in < 1ms for any realistic place count.

---

## D-06 Pill vs Bottom Sheet Collision

### Current Layout in `SavedPlacesMapView`

```swift
// SavedPlacesMapView.swift lines 76–177 (simplified)
ZStack(alignment: .bottom) {
    Map(...)
        .ignoresSafeArea(.all)
    BottomSheetView(state: $sheetState) { ... }   // Layer 2: sheet
}
.overlay(alignment: .bottomTrailing) {
    // FAB at .padding(.bottom, 216)               // Layer 3: FAB overlay
}
```

The FAB sits at `padding(.bottom, 216)` — 200pt peek height + 16pt gap — above the sheet peek's top edge. This ensures the FAB is always visible above the peek handle.

### Recommendation: Pill Replaces FAB at Same Inset

The pill replaces the lone FAB. Use the same 216pt bottom padding (UI-SPEC confirmed this value). Change `alignment: .bottomTrailing` to `alignment: .bottom` for a centered pill.

```swift
.overlay(alignment: .bottom) {
    QuickActionPill(...)
        .padding(.bottom, 216)
}
```

**Z-order is correct automatically.** The `.overlay` modifier renders above the `ZStack`, so the pill always renders above the sheet. No explicit `zIndex` needed.

**When sheet expands to full:** The pill stays visible at its fixed offset from the screen bottom. The sheet content scrolls within the sheet's frame; the pill is overlaid on the map layer, not on the sheet. No special handling needed for the full state. (UI-SPEC: "Sheet expanded to full → Pill stays visible.")

**The only collision risk** is if `peekFraction` were changed to something larger than 0.25 (which would push the peek top above 200pt and overlap the pill at 216pt). Since peekFraction stays 0.25, and 0.25 × 815pt ≈ 204pt < 216pt, there is a 12pt gap. This is tight but intentional — confirmed in UI-SPEC.

---

## Tab Reorder / Removal Mechanics in SwiftUI (iOS 26)

### The Change

Current `TabView` order (RootView.swift lines 23–41):
1. `HomeView` — tab label "Home", image "house"
2. `PlacesView` — "Places", "mappin.and.ellipse"
3. `SavedPlacesMapView` — "Map", "map"
4. `TrackingView` — "Tracking", "globe.americas.fill"
5. `PlannerView` — "Planner", "calendar"
6. `SettingsView` — "Settings", "gearshape"

Target order:
1. `SavedPlacesMapView` — "Map", "map"
2. `PlacesView` — "Places", "mappin.and.ellipse"
3. `TrackingView` (renamed) — "Passport", [new icon]
4. `PlannerView` — "Planner", "calendar"
5. `SettingsView` — "Settings", "gearshape"

### Default Tab Selection

The current `RootView.swift` `TabView` has **no `@SceneStorage` or `@State` selection binding** — it uses the implicit default, which is the first tab in the body. With `SavedPlacesMapView` as the first view in the `TabView` body, the app will automatically open to the Map tab on every launch. No additional code is needed.

**iOS 26 / Liquid Glass tab bar:** iOS 26 introduced a new Liquid Glass tab bar appearance. It does not change the `TabView` API. The `.tint(theme.colors.accent)` modifier on the `TabView` (RootView line 42) remains the correct way to tint the active tab indicator. No changes needed for iOS 26 compatibility.

### `@SceneStorage` Consideration

The current codebase does NOT use `@SceneStorage` for tab selection. This is intentional — the app always opens to the first tab. Adding `@SceneStorage` would restore the user's last-visited tab across launches, which is NOT part of this phase's scope. Do not introduce it here.

### Liquid Glass Tab Bar Gotcha

On iOS 26, the tab bar may apply a blur/glass effect that reduces the visual prominence of the border between the sheet peek and the tab bar. This is a cosmetic platform behavior, not a bug. The 216pt pill inset and the peek height are calculated in points, unaffected by this visual treatment.

---

## Passport Icon: `stamp.fill` Not Available

**Verified:** `stamp.fill` is **not available** on macOS 26.3.1 / iOS 26 SF Symbols. Running `NSImage(systemSymbolName: "stamp.fill", ...)` returns `nil`.

**UI-SPEC instruction:** "Fall back to `globe.americas.fill` if `stamp.fill` is unavailable."

**Recommendation:** `globe.americas.fill` is the correct fallback (already used in the current codebase). However, there are two stronger passport-metaphor options that **do exist**:

| Symbol | Verified | Metaphor fit | Recommendation |
|--------|----------|-------------|----------------|
| `globe.americas.fill` | EXISTS | Tracking/world — current icon | Acceptable fallback |
| `book.closed.fill` | EXISTS | Passport booklet | Strong — looks like a passport |
| `ticket.fill` | EXISTS | Stamp/entry ticket | Strong passport metaphor |
| `suitcase.fill` | EXISTS | Travel | Broad but travel-native |

**Recommendation:** Use `book.closed.fill` — it is the closest visual metaphor to a physical passport (a closed booklet). If the user has a strong preference for the globe, `globe.americas.fill` is also valid. This is Claude's discretion per CONTEXT.md D-07.

---

## Architecture Patterns

### System Architecture — Phase 7 Change Surface

```
TripTrackerApp
└── RootView (TabView)
    ├── [1] SavedPlacesMapView  ← was tab 3; becomes tab 1 (NAV-01)
    │   ├── Map (full-bleed)
    │   ├── RegionHeaderOverlay (NEW — D-05)
    │   ├── QuickActionPill (NEW — D-06, replaces FAB)
    │   └── BottomSheetView (unchanged — bottomInset: 0)
    ├── [2] PlacesView (unchanged)
    ├── [3] TrackingView → renamed "Passport" (NAV-03)
    │   ├── TrackingMapView (globe, unchanged)
    │   ├── BottomSheetView (bottomInset: tabBar+safeArea — D-08 fix)
    │   │   ├── [data] StatChips + hint text
    │   │   └── [empty] PassportEmptyState (NEW — D-09)
    │   └── toolbarVisibility(.hidden) (unchanged)
    ├── [4] PlannerView (unchanged)
    └── [5] SettingsView (unchanged)

DELETED: HomeView.swift + HomeView tab entry
```

### Recommended File Structure

No new directories. All changes are in existing files:

```
TripTracker/
  App/
    RootView.swift            MODIFIED — tab reorder/removal, Passport rename
  Features/
    Home/
      HomeView.swift          DELETED
    Map/
      SavedPlacesMapView.swift  MODIFIED — RegionHeaderOverlay, QuickActionPill, FAB removal
      BottomSheetView.swift     MODIFIED — bottomInset param (additive)
    Tracking/
      TrackingView.swift        MODIFIED — Passport rename, D-08 fix, PassportEmptyState
```

New view components (`RegionHeaderOverlay`, `QuickActionPill`, `PassportEmptyState`) should be defined as private structs within their host files or extracted to small companion files in the same feature folder. Given phase scope, inline private structs are preferred — no new feature folders needed.

### Pattern 1: Pill Above Sheet — Overlay-on-ZStack

The map hero already uses this pattern for the FAB (SavedPlacesMapView.swift lines 142–158). The pill follows the same pattern: `.overlay(alignment: .bottom)` on the outer `ZStack`, with a fixed `padding(.bottom, 216)`.

```swift
// Source: SavedPlacesMapView.swift lines 142–158 (existing FAB pattern)
ZStack(alignment: .bottom) {
    Map(...).ignoresSafeArea(.all)
    BottomSheetView(...) { ... }
}
.overlay(alignment: .bottom) {
    QuickActionPill(
        onSavePlace: { isAddingPlace = true },
        onPlanAdventure: { /* switch to Planner tab */ },
        onImport: { isAddingPlace = true /* or trigger import */ }
    )
    .padding(.bottom, 216)
}
```

### Pattern 2: Empty State in Sheet Peek Content

The empty state is conditional on the `@Query` arrays already in `TrackingView`. The sheet content area shows either `PassportEmptyState` or the stat chips depending on data presence:

```swift
// TrackingView.swift — within BottomSheetView content
Group {
    if visitedPlaces.isEmpty && visitedParks.isEmpty && completedTrails.isEmpty {
        PassportEmptyState(onMarkVisited: { /* navigate to Places tab */ })
    } else {
        // Existing stat chips + hint text
        HStack { StatChipView(...) ... }
        Text("Swipe up for parks & trails")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textSecondary)
            .opacity(sheetState == .full ? 0 : 1)
            .accessibilityHidden(sheetState == .full)
    }
}
```

### Pattern 3: BottomSheetView bottomInset Parameter

Additive change — does not break existing call sites:

```swift
// BottomSheetView.swift — additive
struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    var bottomInset: CGFloat = 0    // NEW — default 0 preserves existing behavior
    @ViewBuilder var content: () -> Content
    // ...
    // In GeometryReader:
    let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset  // MODIFIED
```

Call site in `TrackingView.swift`:

```swift
// TrackingView.swift — GeometryReader at ZStack level
GeometryReader { geo in
    ZStack(alignment: .bottom) {
        TrackingMapView(...).ignoresSafeArea(.all)
        BottomSheetView(
            state: $sheetState,
            bottomInset: 49 + geo.safeAreaInsets.bottom    // tab bar chrome + safe area
        ) { ... }
    }
}
```

### Anti-Patterns to Avoid

- **Attaching DragGesture to the VStack in BottomSheetView:** DragGesture is intentionally on the Capsule handle only (BottomSheetView.swift line 47). Do not move it.
- **Using `.sheet(presentationDetents:)` instead of BottomSheetView:** D-14 prohibits this.
- **Hard-coded colors/spacing/radii:** Every new view must use `theme.colors.*`, `theme.spacing.*`, `theme.radii.*`. No hex literals, no `Color.black`, no raw `CGFloat` spacing values.
- **Custom `Annotation` for map pins:** MAP-08 — `Marker` only on `SavedPlacesMapView`.
- **Geocoding in `onMapCameraChange`:** Use stored `.region` field, not `MKGeocodingRequest`, for the region header.
- **Forking `BottomSheetView`:** Extend with the `bottomInset` parameter; do not create a separate `PassportBottomSheetView`.
- **`@SceneStorage` for tab selection:** Not part of this phase; do not introduce it.
- **Reverse-engineering tab bar height from UIKit:** Use `49 + geo.safeAreaInsets.bottom`. Attempting `UITabBarController` introspection from a SwiftUI context is fragile.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Viewport-based pin filtering for region count | Custom spatial query | `filterByViewport()` (free function, `SavedPlacesMapView.swift` line 35) | Already exists, already tested in `ViewportPredicateTests.swift` |
| Bottom safe area measurement | UIKit introspection | `@Environment(\.safeAreaInsets)` or `GeometryReader.safeAreaInsets` | SwiftUI-native, Swift 6 safe |
| Sheet height calculation | Pixel math on device model | `GeometryReader.size.height - bottomInset` | Handles all device sizes automatically |
| Tab navigation from empty state CTA | Custom coordinator | `@SceneStorage`-bound tab selection or simple `@Binding<Int>` passed into `TrackingView` | Platform-idiomatic; see Navigation section below |

**Tab navigation from empty state:** The `PassportEmptyState` CTA ("Mark a place visited") needs to switch to the Places tab. The cleanest approach for the current codebase (no `@State selectedTab` in `RootView`) is to add a `@State private var selectedTab: Int = 0` to `RootView` and bind it to `TabView(selection: $selectedTab)`. Pass a `switchToPlaces` closure down into `TrackingView` and `PassportEmptyState`. This is a small, targeted addition to `RootView` that does not require `@SceneStorage`.

---

## Common Pitfalls

### Pitfall 1: GeometryReader Coordinate Space Mismatch

**What goes wrong:** The `GeometryReader` wrapping the `ZStack` in `TrackingView` will report `.safeAreaInsets.bottom = 0` if placed inside a view that already ignores safe areas.

**Why it happens:** `.ignoresSafeArea()` strips the safe area inset from the descendant geometry. If you read `geo.safeAreaInsets.bottom` from inside a geometry reader that is inside a `.ignoresSafeArea(.all)` context, you get 0.

**How to avoid:** Place the outer `GeometryReader` at the `body` level of `TrackingView`, outside the `ZStack`. The `ZStack` and its `.ignoresSafeArea(.all)` child live inside the geometry reader's content. The geometry reader itself is not marked `.ignoresSafeArea`, so it reports the correct insets.

```swift
var body: some View {
    GeometryReader { geo in       // CORRECT: outside the ZStack
        ZStack(alignment: .bottom) {
            TrackingMapView(...).ignoresSafeArea(.all)
            BottomSheetView(state: $sheetState, bottomInset: 49 + geo.safeAreaInsets.bottom) { ... }
        }
    }
    .toolbarVisibility(.hidden, for: .navigationBar)
    // .task { ... }  // modifiers outside GeometryReader
}
```

**Warning signs:** Sheet still off-screen after fix; `print(geo.safeAreaInsets.bottom)` shows 0.

### Pitfall 2: Region Header Shows Wrong Count After Filter Chip Change

**What goes wrong:** The region header shows a count from all places, not just the filtered places.

**Why it happens:** `SavedPlacesMapView` has a separate `@Query filteredPlaces` inside `MapPlaceListContent`, but the outer view's `@Query allPlaces` is unfiltered. The region header would use `allPlaces` (unfiltered) if not handled carefully.

**How to avoid:** For MVP, the region header uses `allPlaces` (all pins in the viewport regardless of filter state). This is intentional — the header says "N saved here", not "N matching your filter here". If filter-awareness is added later, it is a separate enhancement. Do not complicate the region header with filter state for this phase.

### Pitfall 3: `onMapCameraChange` Fires During Sheet Drag

**What goes wrong:** Dragging the bottom sheet can cause the map behind it to shift (due to safe area changes or layout recalculation), triggering `onMapCameraChange` and causing the region header to flicker.

**Why it happens:** `onMapCameraChange(frequency: .onEnd)` fires only when the camera settles, not during continuous movement. Sheet dragging should not move the map camera. This pitfall is theoretical — the `.onEnd` frequency makes it unlikely.

**How to avoid:** Use `frequency: .onEnd` (already in use at `SavedPlacesMapView.swift` line 95). Do not change to `.continuous`.

### Pitfall 4: DragGesture Still Attached to Handle Only (Existing Constraint)

**What goes wrong:** Moving the DragGesture to the outer `VStack` in `BottomSheetView` causes gesture conflicts with the `ScrollView` in the full state.

**Why it happens:** Documented in `BottomSheetView.swift` header comment and CONTEXT.md established patterns. The DragGesture is intentionally scoped to the `Capsule` handle (line 47).

**How to avoid:** Do not touch the DragGesture location when adding `bottomInset`. The parameter change is in the offset calculation only (line 38 equivalent).

### Pitfall 5: Pill "Plan adventure" Button Has No Tab Switching Mechanism Yet

**What goes wrong:** The "Plan adventure" pill button needs to switch to the Planner tab, but `SavedPlacesMapView` has no access to the `TabView` selection state.

**Why it happens:** Tab selection in `RootView` is currently implicit (no `@State selectedTab`). `SavedPlacesMapView` cannot switch tabs without an external binding.

**How to avoid:** As part of the tab surgery in `RootView`, add `@State private var selectedTab: Int = 0` and bind it to `TabView(selection: $selectedTab)`. Pass a `switchToPlanner: () -> Void` closure down into `SavedPlacesMapView` (and a `switchToPlaces: () -> Void` for the empty state CTA). Alternatively, use a shared `@Observable` navigation coordinator injected at app root. The closure approach is simpler and does not require a new type.

### Pitfall 6: Deleting `HomeView.swift` Leaves a Dangling Reference

**What goes wrong:** Xcode reports "Cannot find type 'HomeView' in scope" if the `.tabItem` in `RootView.swift` is removed but the file is not deleted, or vice versa.

**Why it happens:** Both the tab entry in `RootView` and the source file must be removed. Xcode does not automatically clean up either side.

**How to avoid:** In the same commit — remove the `HomeView()` tab entry from `RootView.swift` AND delete `HomeView.swift` from the target. Verify the target membership is also cleared in Xcode project settings (the `.xcodeproj` file references the file).

---

## Code Examples

### Example 1: BottomSheetView with bottomInset (additive change)

```swift
// Source: BottomSheetView.swift — additive parameter only
struct BottomSheetView<Content: View>: View {
    @Binding var state: SheetState
    var bottomInset: CGFloat = 0      // NEW — default 0, no existing call sites break

    // ... (other properties unchanged)

    var body: some View {
        GeometryReader { geometry in
            let screenHeight = geometry.size.height
            let peekHeight = screenHeight * peekFraction
            let fullHeight = screenHeight * fullFraction
            let currentHeight = state == .peek ? peekHeight : fullHeight
            let targetOffset = screenHeight - currentHeight + dragOffset - bottomInset  // MODIFIED
            // ... (rest unchanged)
        }
    }
}
```

### Example 2: TrackingView with GeometryReader and bottomInset

```swift
// Source: TrackingView.swift — wrap body in GeometryReader, pass bottomInset
var body: some View {
    GeometryReader { geo in
        ZStack(alignment: .bottom) {
            TrackingMapView(
                visitedPolygons: viewModel.visitedPolygons,
                // ...
            )
            .ignoresSafeArea(.all)

            BottomSheetView(
                state: $sheetState,
                bottomInset: 49 + geo.safeAreaInsets.bottom
            ) {
                // sheet content — unchanged structure
            }
        }
    }
    .toolbarVisibility(.hidden, for: .navigationBar)
    // .task { ... } and .onChange { ... } modifiers unchanged, moved outside GeometryReader
}
```

### Example 3: RootView tab selection binding for CTA navigation

```swift
// Source: RootView.swift — add @State selectedTab, expose closures
struct RootView: View {
    // ...
    @State private var selectedTab: Int = 0   // NEW

    var body: some View {
        // ...
        TabView(selection: $selectedTab) {    // MODIFIED
            SavedPlacesMapView(
                onPlanAdventure: { selectedTab = 3 }   // Planner is tab index 3
            )
            .tabItem { Label("Map", systemImage: "map") }
            .tag(0)

            PlacesView()
                .tabItem { Label("Places", systemImage: "mappin.and.ellipse") }
                .tag(1)

            TrackingView(
                onNavigateToPlaces: { selectedTab = 1 }   // for empty state CTA
            )
            .tabItem { Label("Passport", systemImage: "book.closed.fill") }
            .tag(2)

            PlannerView()
                .tabItem { Label("Planner", systemImage: "calendar") }
                .tag(3)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(4)
        }
        .tint(theme.colors.accent)
        // ... rest unchanged
    }
}
```

### Example 4: Region header algorithm (synchronous, no geocoding)

```swift
// Source: research analysis — new file-level free function for testability
func regionLabel(
    for places: [SavedPlace],
    visibleRegion: MKCoordinateRegion?
) -> (name: String, count: Int)? {
    guard let region = visibleRegion, !places.isEmpty else { return nil }
    let minLat = region.center.latitude - region.span.latitudeDelta / 2
    let maxLat = region.center.latitude + region.span.latitudeDelta / 2
    let minLon = region.center.longitude - region.span.longitudeDelta / 2
    let maxLon = region.center.longitude + region.span.longitudeDelta / 2
    let visible = filterByViewport(places, minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon)
    guard !visible.isEmpty else { return nil }
    let counts = Dictionary(grouping: visible.compactMap { $0.region }) { $0 }.mapValues { $0.count }
    guard let top = counts.max(by: { $0.value < $1.value }) else { return nil }
    // Majority rule: only show if top region accounts for >= half of visible pins
    guard top.value * 2 >= visible.count else { return nil }
    return (name: top.key, count: visible.count)
}
```

This function can be extracted as a file-level free function (same pattern as `filterByViewport`) for unit-testability.

---

## Runtime State Inventory

This is a **presentation refactor only** — no database keys, cloud records, or OS-registered state use the "Home", "Tracking", or file names being changed.

| Category | Items Found | Action Required |
|----------|-------------|-----------------|
| Stored data | No SwiftData model field stores "Tracking" or "Home" as a user-visible value | None — no migration |
| Live service config | No external service (CloudKit, NPS API, Firebase) references tab names | None |
| OS-registered state | No Task Scheduler, launchd, or pm2 entries | None |
| Secrets/env vars | No environment variables reference tab names | None |
| Build artifacts | `HomeView.swift` must be removed from the Xcode target (`.xcodeproj`) in addition to file deletion | Remove from target; `Home/` folder can be deleted if empty |

**Nothing found in any category beyond the Xcode target membership for HomeView.swift.**

---

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| Xcode with iOS 26 SDK | All SwiftUI changes | ✓ | macOS 26.3.1 confirmed | — |
| iOS 26 simulator | On-simulator verification | ✓ | Devices listed (iPhone 16 Pro etc.) | — |
| SF Symbols 7 | `book.closed.fill`, `ticket.fill` | ✓ | Verified via `NSImage(systemSymbolName:)` | `globe.americas.fill` if any symbol missing |
| `stamp.fill` | D-07 preferred icon | ✗ | Not in SF Symbols on current SDK | `book.closed.fill` (verified) |

---

## Validation Architecture

`workflow.nyquist_validation: true` in `.planning/config.json` — this section is required.

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`import Testing`) — confirmed from `ViewportPredicateTests.swift`, `StatsComputationTests.swift` |
| Config file | None explicit — Xcode scheme drives test target `TripTrackerTests` |
| Quick run command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -only-testing TripTrackerTests` |
| Full suite command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro'` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| NAV-01 | App opens to Map tab (SavedPlacesMapView) as first tab; no Home tab visible | Manual — tab bar UI | On-simulator launch check | N/A — UI-only |
| NAV-01 | HomeView type no longer referenced in any source file | Automated (grep) | `grep -r "HomeView" TripTracker/ --include="*.swift"` returns empty | N/A — grep gate |
| NAV-02 | QuickActionPill renders with 3 buttons above the sheet peek | Manual — visual on simulator | Visual check | N/A — UI-only |
| NAV-02 | Pill Save place button opens AddPlaceView sheet | Manual — tap test on simulator | Tap test | N/A — UI-only |
| NAV-02 | Pill Plan adventure button switches to Planner tab | Manual — tap test on simulator | Tap test | N/A — UI-only |
| NAV-03 | Tab label reads "Passport" not "Tracking" | Manual — tab bar visual | On-simulator check | N/A — UI-only |
| NAV-03 | No UI-visible string "Tracking" remains (grep) | Automated (grep) | `grep -r '"Tracking"' TripTracker/ --include="*.swift"` | N/A — grep gate |
| NAV-04 | Passport sheet peek visible above tab bar, grabbable | Manual — on simulator drag test | On-simulator interaction | N/A — UI-only |
| NAV-04 | regionLabel() returns nil for indeterminate region | Unit test | `xcodebuild test -only-testing TripTrackerTests/NavigationTests` | ❌ Wave 0 |
| NAV-04 | regionLabel() returns majority region when > 50% pins agree | Unit test | Same | ❌ Wave 0 |
| NAV-05 | Empty state shown when all three @Query arrays are empty | Manual — fresh simulator install | Launch with empty data | N/A — UI-only |
| D-08 fix | bottomInset calculation: 49 + safeAreaInsets.bottom | Unit test (pure logic) | `xcodebuild test -only-testing TripTrackerTests/NavigationTests` | ❌ Wave 0 |

### Testable Pure Logic in This Phase

Two new free functions are unit-testable:
1. `regionLabel(for:visibleRegion:)` — pure function, no SwiftUI, no async
2. Indirectly tests `filterByViewport` (already tested in `ViewportPredicateTests.swift`)

The `bottomInset` parameter change in `BottomSheetView` is pure arithmetic — testable as a unit calculation.

### Sampling Rate

- **Per task commit:** Compile check (`xcodebuild build -scheme TripTracker`)
- **Per wave merge:** `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -only-testing TripTrackerTests`
- **Phase gate:** Full suite green + on-simulator manual checks for NAV-01 through NAV-05

### Wave 0 Gaps

- [ ] `TripTrackerTests/NavigationTests/RegionHeaderTests.swift` — covers `regionLabel()` pure logic
- [ ] `TripTrackerTests/NavigationTests/BottomSheetInsetTests.swift` — covers `bottomInset` arithmetic (optional but straightforward)

*(Existing test infrastructure in `TripTrackerTests` covers foundation; new folder `NavigationTests` needed for Phase 7 logic.)*

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | No | — |
| V3 Session Management | No | — |
| V4 Access Control | No | — |
| V5 Input Validation | No | No user text input in this phase |
| V6 Cryptography | No | — |

No new security surface in this phase. The pill buttons trigger existing flows (AddPlaceView, PlannerView) which have their own security handling. The region header reads only in-memory SwiftData records. No network calls are introduced.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | Tab bar chrome height is ~49pt on all current iPhones (iPhone 16 family) | D-08 fix | If iOS 26 Liquid Glass bar is taller, the peek will still be partially obscured — adjust constant; low impact |
| A2 | `book.closed.fill` is the strongest passport metaphor among available SF Symbols | Icon recommendation | Cosmetic only; user or planner may prefer `globe.americas.fill` |
| A3 | `onMapCameraChange(frequency: .onEnd)` does not fire during sheet drag in iOS 26 | Pitfall 3 | If it does fire, region header flickers during drag — add a `@State isDragging` guard |

**All code-based claims in this document are VERIFIED by reading the actual source files.** No package names are recommended (no packages installed). No external API behavior is assumed (region header uses stored data only).

---

## Open Questions (RESOLVED)

> All three questions are resolved by the Phase 7 plans. Markers added per plan-checker Dimension 11.

1. **Tab bar height on iOS 26 Liquid Glass**
   - What we know: iPhone tab bar chrome is historically 49pt; safe area inset adds ~34pt on notched iPhones
   - What's unclear: Whether iOS 26's Liquid Glass tab bar changes the 49pt chrome height
   - Recommendation: Use `49 + geo.safeAreaInsets.bottom` as the initial `bottomInset`; add a one-line `print` in DEBUG builds to validate on first simulator run; adjust if wrong
   - **RESOLVED:** Use `49 + geo.safeAreaInsets.bottom` (Plan 07-02). Validate the 49pt constant on first simulator run; adjust only if the Liquid Glass chrome differs.

2. **Empty state CTA: tab switching approach**
   - What we know: `RootView.swift` has no `@State selectedTab` binding today
   - What's unclear: Whether to add a simple `@State` binding or introduce an `@Observable` navigation coordinator
   - Recommendation: Add `@State private var selectedTab: Int = 0` to `RootView` and pass closures — minimal surface, no new types required
   - **RESOLVED:** `@State private var selectedTab: Int = 0` on `RootView` + closures (Plan 07-03). No navigation-coordinator type introduced.

3. **Import pill button destination**
   - What we know: The pill includes an "Import place" button; the import flow is currently triggered by the share sheet (external to the app)
   - What's unclear: What the "Import place" pill button should open inside the app — `AddPlaceView` with a URL field, or a dedicated import screen
   - Recommendation: For this phase, wire "Import place" to `AddPlaceView` (same as Save place) with a pre-selected tab or mode if `AddPlaceView` supports URL entry. If `AddPlaceView` has no import-specific mode, wire it to `AddPlaceView` and leave the deeper differentiation for a future import phase.
   - **RESOLVED:** Wire "Import place" to `AddPlaceView` for this phase (Plan 07-01). A dedicated import entry point is deferred to a future import phase.

---

## Sources

### Primary (HIGH confidence — verified by reading actual source files)
- `TripTracker/App/RootView.swift` — tab structure, current order, import wiring
- `TripTracker/Features/Map/BottomSheetView.swift` — `GeometryReader` height calculation, `targetOffset` formula, `peekFraction`, DragGesture location
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — existing FAB pattern (`padding(.bottom, 216)`), `onMapCameraChange`, `allPlaces` query, `filterByViewport` usage
- `TripTracker/Features/Tracking/TrackingView.swift` — `.ignoresSafeArea(.all)`, `.toolbarVisibility(.hidden)`, `ZStack`, `@Query` arrays, `BottomSheetView` call site
- `TripTracker/Models/SchemaV4.swift` — `SavedPlace.region: String?`, `SavedPlace.country: String?` fields
- `TripTracker/Theme/Theme.swift` — token names, spacing values (xs=4, s=8, m=12, l=16, xl=24, xxl=32), typography roles
- `TripTrackerTests/CoreSaveLoopTests/ViewportPredicateTests.swift` — test framework (`import Testing`), container setup pattern
- SF Symbols availability check via `NSImage(systemSymbolName:)` — `stamp.fill` NOT FOUND; `book.closed.fill`, `ticket.fill`, `globe.americas.fill` all FOUND

### Secondary (MEDIUM confidence)
- `TripTracker/App/TripTrackerApp.swift` — no `@SceneStorage` tab selection; confirms implicit first-tab default
- `.planning/phases/07-navigation-ia-overhaul/07-UI-SPEC.md` — approved visual contract; spacing values, component specs
- `.planning/phases/07-navigation-ia-overhaul/07-CONTEXT.md` — locked decisions, Claude's discretion scope

### Tertiary (informational)
- iOS HIG (training knowledge): tab bar chrome 49pt, minimum tap target 44pt — consistent with UI-SPEC

---

## Metadata

**Confidence breakdown:**
- D-08 root cause and fix: HIGH — derived directly from reading `BottomSheetView.swift` + `TrackingView.swift` source; arithmetic is deterministic
- Standard stack: HIGH — no new packages; all existing verified code
- Tab reorder mechanics: HIGH — `RootView.swift` fully read; no `@SceneStorage` to worry about
- Region header approach: HIGH — `SavedPlace.region` field verified in `SchemaV4.swift`; `filterByViewport` helper verified in `SavedPlacesMapView.swift`
- Pill/sheet collision: HIGH — 216pt inset verified in `SavedPlacesMapView.swift` line 157
- Icon availability: HIGH — verified via `NSImage(systemSymbolName:)` on current SDK
- Tab bar chrome height: MEDIUM — 49pt is historical constant; iOS 26 Liquid Glass may differ

**Research date:** 2026-06-28
**Valid until:** 2026-07-28 (stable iOS/SwiftUI APIs; icon availability is static for this SDK version)
