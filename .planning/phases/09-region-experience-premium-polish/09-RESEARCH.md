# Phase 9: Region Experience & Premium Polish — Research

**Researched:** 2026-07-05
**Domain:** SwiftUI MapKit clustering, SwiftData search predicates, SwiftUI animation/haptics, theme-token enforcement, first-launch onboarding
**Confidence:** HIGH — all findings are grounded in the live codebase; iOS 26 / SwiftUI API claims are from established patterns in the project's own Phase 7–8 code

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

**Region browser (P2 item 1)**
- D-01: UI form is a horizontal chips rail floating on the map, extending the existing `RegionHeaderOverlay` floating-element language.
- D-02: Chip vocabulary is canonical states/countries derived from `stateCode`/`countryCode` (SchemaV4), translated to display names via RegionCatalog. Free-text `region` is NOT the chip key. Pre-Phase-8 places with nil codes need explicit fallback.
- D-03: Tapping a chip does camera jump + persistent region filter: writes into the shared `FilterState`, shown as a dismissible filter pill on both Map and Places tabs. Cleared on explicit dismiss or new chip selection.

**Density signal (P2 item 2)**
- D-04: Grid-cluster count bubbles at low zoom; real `Marker` pins past a zoom threshold. Pure-computation, no UIViewRepresentable rewrite.
- D-05: Scoped exception to D-16/MAP-08: custom SwiftUI `Annotation` views are permitted for cluster bubbles only — they render only at low zoom when total annotation count is small (~≤20).
- D-06: Tapping a cluster bubble zooms the camera into the cluster's bounds.
- D-07: Cluster recompute debounced off existing `onMapCameraChange(frequency: .onEnd)`.

**Places search & grouping (P2 item 3)**
- D-08: Search scope is name + region + locality (OR of `localizedStandardContains` across three fields in `#Predicate`).
- D-09: List structure is region-grouped sections with count headers via `Dictionary(grouping:)` after `@Query` filter.
- D-10: Section headers use descriptive `region` vocabulary; chips = canonical. Places with empty `region` group under canonical state name or "Unsorted".
- D-11: Search UI is native `.searchable` patched with theme tokens (tint, search field background).
- D-12: Search AND semantics with FilterState chips. Short-circuit when text is empty.

**Celebration moment (P2 item 4)**
- D-13: Tiered celebration. All mark-visited surfaces get inline spring + `.sensoryFeedback(.success)`. Full passport-stamp overlay reserved for milestones: marking a National Park visited, and first place in a new state/country.
- D-14: Passport bridge — "Utah added to your Passport" stamp/toast when visit lights a new state/country.
- D-15: Reduce Motion fallback is crossfade + haptic only, following `@Environment(\.accessibilityReduceMotion)` guard pattern.

### Claude's Discretion

- **Theme-token cleanup (P2 item 6):** mechanical elimination of ~11 hard-coded colors and ~12 hard-coded fonts in `Features/`. Planner decides file-by-file approach.
- **Import onboarding (P2 item 5):** lightweight contextual approach — a first-launch moment surfacing the TikTok/share-sheet import path. Exact surface (empty-state education, one-time tip card, or brief sheet) is planner/researcher's call within theme tokens + Reduce Motion.
- Exact chip styling, cluster bubble styling, zoom threshold value, stamp animation design, toast mechanics — all within theme tokens.

### Deferred Ideas (OUT OF SCOPE)

None — discussion stayed within phase scope.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| P2-1 | Region browser / jump-to-region chips rail on map | D-01–D-03; FilterState extension; RegionCatalog chip derivation |
| P2-2 | Density signal — cluster count bubbles at low zoom | D-04–D-07; pure grid-cluster engine; Annotation scoped exception |
| P2-3 | Places list search + region grouping | D-08–D-12; .searchable + #Predicate OR; Dictionary(grouping:) sections |
| P2-4 | Celebration moment on mark-visited + passport bridge | D-13–D-15; .sensoryFeedback(.success); spring animation; Reduce Motion guard |
| P2-5 | First-launch import onboarding | @AppStorage flag; empty-state tip card or sheet |
| P2-6 | Theme-token cleanup + Planner Form restyle | Audit of 11 color + 12 font violations documented below |
</phase_requirements>

---

## Summary

Phase 9 gives the core promise an explicit UI and removes every premium seam that the Phase 8 hands-on audit identified. All six deliverables are strictly additive to the existing codebase — no schema changes, no new frameworks, no architectural rewrites. The foundational work landed in Phase 8 (canonical `stateCode`/`countryCode` in SchemaV4, `RegionCatalog`, `RegionResolver`) gives this phase a ready-made data source for region chips and milestone detection. The existing `FilterState` @Observable needs two new properties; the existing `onMapCameraChange` throttle already debounces cluster recomputes; the existing Reduce Motion guard pattern in three views is the template for celebration fallback.

The biggest precision challenge is the `#Predicate` search across three optional fields — `localizedStandardContains` on optionals requires careful unwrapping to avoid a compile-time error. The cluster geometry is a pure-Swift bounding-box grid that avoids UIViewRepresentable entirely. The milestone check ("first place in new state") is a one-line Set comparison at mark-visited time. The token cleanup is fully mechanical — every violation is listed by file and line below.

**Primary recommendation:** Execute the six deliverables in wave order: (1) FilterState + chip rail, (2) cluster engine + annotation rendering, (3) search + grouped list, (4) celebration + milestone, (5) onboarding, (6) token sweep. Each wave is independently testable and verifiable.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Region chip data derivation | Client (SwiftData @Query) | — | Chips are derived from canonical codes stored in the existing SavedPlace model; no server needed |
| Camera jump on chip tap | Client (MapKit MapCameraPosition) | — | `MapCameraPosition.region(_:)` with an `MKCoordinateRegion` computed from filtered places' bounding box |
| Filter persistence across tab switches | Client (FilterState @Observable, session-scoped) | — | FilterState is already injected at app root; gains a `regionFilter` property |
| Cluster geometry computation | Client (pure Swift) | — | Bounding-box grid, no MapKit clustering API; computed synchronously off @Query results |
| Cluster rendering | Client (SwiftUI Map Annotation) | — | D-05 scoped exception; Annotation only for cluster bubbles at low zoom |
| Search predicate | Client (SwiftData #Predicate) | — | OR of localizedStandardContains across name/region/locality; in-memory grouping after fetch |
| Mark-visited celebration | Client (SwiftUI animation + sensoryFeedback) | — | .sensoryFeedback(.success) is a SwiftUI view modifier; spring animation; no server |
| Milestone detection ("first place in new state") | Client (TrackingStats pipeline) | — | Set comparison at mark-visited time using existing stateCode canonical field |
| Import onboarding flag | Client (@AppStorage, UserDefaults) | — | Single Bool; no server, no CloudKit — first-launch only UX state |
| Token cleanup | Client (Feature views) | — | Mechanical replacement of hard-coded literals with theme tokens |

---

## Standard Stack

This phase adds no new external dependencies. All capabilities are served by existing project APIs.

### Core (all already in project)

| Library | iOS Floor | Purpose | Status |
|---------|-----------|---------|--------|
| SwiftUI `Map` + `Annotation` | iOS 17 | Cluster bubble rendering (D-05 scoped exception) | In project; `Annotation` used in zero places today |
| SwiftUI `.sensoryFeedback` | iOS 17 | Haptic on mark-visited | Not yet used anywhere (grep confirmed); first use this phase |
| SwiftUI `.searchable` | iOS 15 | Places list search bar | Used in `PlaceSearchView`; new usage in `PlacesView` |
| SwiftData `#Predicate` | iOS 17 | Search across name/region/locality | Used everywhere; extension for OR search |
| MapKit `MapCameraPosition` | iOS 17 | Camera jump on chip tap | In `SavedPlacesMapView` already |
| `@AppStorage` | iOS 14 | First-launch onboarding flag | Used nowhere yet; first use this phase |
| `RegionCatalog` | — | Chip display-name derivation from stateCode/countryCode | Shipped Phase 8; full code available |
| `FilterState` | — | Session-scoped shared filter; gains `regionFilter` property | Shipped Phase 2; `@Observable @MainActor` |

### No New Packages

No `npm install` or Swift Package Manager additions. [VERIFIED: codebase grep]

---

## Package Legitimacy Audit

No external packages are installed this phase.

| Package | Registry | Age | Downloads | Source Repo | slopcheck | Disposition |
|---------|----------|-----|-----------|-------------|-----------|-------------|
| (none) | — | — | — | — | — | N/A |

**Packages removed due to slopcheck [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
User taps region chip
        │
        ▼
FilterState.regionFilter = CanonicalRegion(stateCode: "UT")
        │
        ├──► SavedPlacesMapView reads FilterState
        │         │
        │         ├── camera jumps to region bounding box
        │         ├── dismissible filter pill appears (top overlay)
        │         └── cluster engine re-runs (onMapCameraChange.onEnd)
        │
        └──► PlacesView reads FilterState
                  │
                  └── FilteredPlaceListContent rebuilds #Predicate
                            │
                            └── Dictionary(grouping:) by place.region
                                  └── region-grouped sections with count headers

User searches in Places list
        │
        ▼
filterState.searchText (new property)
        │
        └── FilteredPlaceListContent rebuilds #Predicate
              (AND with region filter, OR across name/region/locality)
              └── grouped sections collapse as search narrows

User marks place/park visited
        │
        ├── spring animation + .sensoryFeedback(.success) [all surfaces]
        │
        └── milestone check: is this the first place in a new state/country?
                  │
                  ├── YES → full stamp overlay + "Utah added to your Passport" toast
                  └── NO  → inline spring only

First launch (Places tab, empty state)
        │
        └── @AppStorage("hasSeenImportOnboarding") == false
                  └── tip card appears with share-sheet import CTA
                        └── on dismiss / "Got it": flip flag to true
```

### Recommended Project Structure Changes

```
TripTracker/
  Core/
    FilterState.swift           # add regionFilter: CanonicalRegion? + searchText: String
  Features/
    Map/
      SavedPlacesMapView.swift  # chip rail overlay + dismissible pill + cluster rendering
      RegionChipRail.swift      # NEW: extracted horizontal chips component
      ClusterAnnotationView.swift  # NEW: themed count bubble view for cluster Annotations
    Places/
      PlacesView.swift          # .searchable + region-grouped sections
    Planner/ (token sweep)
      MultiDaySetupView.swift
      DayTripSetupView.swift
      PlannerView.swift
      ItineraryDraftView.swift
      TripDetailView.swift
      Components/
        DaySection.swift
        ItineraryStopRow.swift
        TripCardView.swift
  Shared/
    CelebrationOverlay.swift    # NEW: stamp animation + toast; consumed by PlaceDetailView,
                                #      ParkDetailSheet, TrailDetailSheet, ItineraryDraftView
```

### Pattern 1: FilterState Region Filter

**What:** Add `regionFilter: CanonicalRegion?` and `searchText: String` to the existing `FilterState` @Observable. `CanonicalRegion` is a value type carrying the display name ("Utah") and the canonical code ("UT") for camera-jump and filtering.

**When to use:** Any view that currently reads `FilterState` and needs to honor the region scope.

```swift
// Source: project — FilterState.swift (Phase 2 pattern, extend same way)
struct CanonicalRegion: Equatable {
    let displayName: String   // "Utah" — for chip label and section grouping
    let stateCode: String?    // "UT" — nil for country-only regions
    let countryCode: String?  // "US" — for international chips
}

@Observable
@MainActor
final class FilterState {
    // Existing properties unchanged
    var selectedTypes: Set<PlaceType> = []
    var selectedPriorities: Set<PlacePriority> = []
    var showVisited: Bool = true
    var showUnvisited: Bool = true

    // Phase 9 additions
    var regionFilter: CanonicalRegion? = nil
    var searchText: String = ""
}
```

### Pattern 2: Chip Rail Derivation from @Query

**What:** Derive the sorted chip list from a `@Query` of all places. Group by `stateCode`/`countryCode`, map codes to display names via `RegionCatalog`, and sort alphabetically. Pre-Phase-8 places with nil codes are collected into a separate fallback.

**When to use:** `RegionChipRail` view at the top of the map overlay.

```swift
// Source: project — RegionCatalog (Phase 8), pattern derived from existing code
// Chips are derived in-memory after @Query fetch — never in #Predicate
private func deriveChips(from places: [SavedPlace]) -> [CanonicalRegion] {
    var seen = Set<String>()
    var chips: [CanonicalRegion] = []

    for place in places {
        if let code = place.stateCode, !code.isEmpty,
           let name = RegionCatalog.geoJSONStateName(forCode: code) {
            let key = "state:\(code)"
            if seen.insert(key).inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: code, countryCode: "US"))
            }
        } else if let code = place.countryCode, !code.isEmpty, code != "US",
                  let name = RegionCatalog.geoJSONCountryName(forCode: code) {
            let key = "country:\(code)"
            if seen.insert(key).inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: nil, countryCode: code))
            }
        }
        // nil-code places: fallback handled separately (D-02)
    }
    return chips.sorted { $0.displayName < $1.displayName }
}
```

### Pattern 3: Grid-Based Cluster Engine

**What:** At low zoom, group places into geographic grid cells. Each occupied cell becomes one cluster bubble. The grid cell size is determined by the visible-region span divided by a constant (e.g. 5×5 grid across the viewport). Returns cluster centers and counts. This is a pure function — no MapKit dependency, fully testable.

**When to use:** Called from `onMapCameraChange(frequency: .onEnd)` in `SavedPlacesMapView`.

```swift
// Source: project pattern — pure free function, mirrors ClusterEngine.swift shape
struct PlaceCluster {
    let center: CLLocationCoordinate2D
    let count: Int
    let boundingRegion: MKCoordinateRegion  // used for zoom-into on tap (D-06)
}

func computeClusters(
    _ places: [SavedPlace],
    in region: MKCoordinateRegion,
    gridSize: Int = 5
) -> [PlaceCluster] {
    // 1. Filter to places inside the visible region
    // 2. Assign each place to a grid cell (floor division of lat/lon by cell span)
    // 3. Group by cell key → cluster
    // 4. For each cluster: compute centroid + bounding region of member coordinates
    // 5. Return only clusters with count > 1 (singletons remain as Marker pins)
}
```

**Zoom threshold (D-04/D-05):** Show cluster bubbles when `visibleRegion.span.latitudeDelta > 10.0` (rough country/state-level zoom). Below that threshold, show real `Marker` pins. The exact value should be tunable — use a private constant, not an inline magic number.

### Pattern 4: #Predicate OR Search

**What:** Extend `FilteredPlaceListContent`'s `#Predicate` to include a search term OR'd across `name`, `region`, and `locality`. The critical rule: `#Predicate` in SwiftData cannot call arbitrary Swift functions — `localizedStandardContains` IS supported on `String`, but optional chaining must be unwrapped first.

**When to use:** `FilteredPlaceListContent` in `PlacesView`.

```swift
// Source: project pattern — FilteredPlaceListContent init, Phase 2 / Phase 3
// CRITICAL: capture all FilterState values as local constants before entering #Predicate
let searchText = filterState.searchText.trimmingCharacters(in: .whitespaces)
let hasSearch = !searchText.isEmpty

_places = Query(filter: #Predicate<SavedPlace> { place in
    // Existing type/priority/status filters (unchanged)
    (typeRaws.isEmpty || typeRaws.contains(place.typeRaw))
    && (priorityRaws.isEmpty || priorityRaws.contains(place.priorityRaw))
    && (showVisited ? true : place.statusRaw != "visited")
    && (showUnvisited ? true : place.statusRaw == "visited")
    // Region filter: match stateCode OR countryCode (D-12 AND semantics)
    && (regionStateCode == nil || place.stateCode == regionStateCode)
    && (regionCountryCode == nil || place.countryCode == regionCountryCode)
    // Search: short-circuit when empty; OR across name/region/locality
    && (!hasSearch
        || place.name.localizedStandardContains(searchText)
        || (place.region != nil && place.region!.localizedStandardContains(searchText))
        || (place.locality != nil && place.locality!.localizedStandardContains(searchText)))
}, sort: \.name)
```

**Pitfall:** `localizedStandardContains` on `String?` does not compile in `#Predicate`. The optional must be force-unwrapped inside a nil-check branch. This is the documented SwiftData predicate limitation — no `.map` or optional chaining allowed inside `#Predicate`.

### Pattern 5: Region-Grouped List Sections

**What:** After `@Query` delivers a `[SavedPlace]`, group in-memory with `Dictionary(grouping:)` keyed by `place.region`. Section header shows "Utah (34)". Empty-region places group under the canonical state name derived from `stateCode`, or "Unsorted" if both are nil (D-10).

```swift
// Source: project pattern — in-memory grouping, mirrors ClusterEngine.dayLabel approach
private var groupedPlaces: [(sectionTitle: String, places: [SavedPlace])] {
    let grouped = Dictionary(grouping: places) { place -> String in
        if let r = place.region, !r.isEmpty { return r }
        if let code = place.stateCode, let name = RegionCatalog.geoJSONStateName(forCode: code) {
            return name
        }
        return "Unsorted"
    }
    return grouped.map { (sectionTitle: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
        .sorted { $0.sectionTitle < $1.sectionTitle }
}
```

### Pattern 6: Celebration + Milestone

**What:** A reusable `CelebrationOverlay` view modifier (or standalone view) that takes a `Bool` binding and an optional `milestoneMessage: String?`. When triggered: spring-animates a stamp icon + text into view, triggers `.sensoryFeedback(.success)`, auto-dismisses after 2.5 seconds.

```swift
// Source: project inspiration — `.sensoryFeedback` confirmed iOS 17+ SwiftUI API [ASSUMED]
// Reduce Motion guard mirrors the project's established pattern (three existing views)
@ViewBuilder
func celebrationOverlay(isPresented: Binding<Bool>, message: String) -> some View {
    self.overlay {
        if isPresented.wrappedValue {
            ZStack {
                Color.black.opacity(0.35)   // ← replace with theme token (surface overlay)
                    .ignoresSafeArea()
                VStack(spacing: theme.spacing.l) {
                    // Stamp icon: e.g. "checkmark.seal.fill" or custom stamp shape
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(theme.colors.accent)
                        .scaleEffect(isPresented.wrappedValue ? 1 : 0.1)
                        .animation(
                            reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.6),
                            value: isPresented.wrappedValue
                        )
                    Text(message)
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .multilineTextAlignment(.center)
                }
                .padding(theme.spacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: theme.radii.lg, style: .continuous)
                        .fill(theme.colors.surface)
                )
            }
            .sensoryFeedback(.success, trigger: isPresented.wrappedValue)
            .onTapGesture { isPresented.wrappedValue = false }
            .task {
                try? await Task.sleep(for: .seconds(2.5))
                isPresented.wrappedValue = false
            }
        }
    }
}
```

**Milestone detection:** At mark-visited time in each surface, compare the set of `stateCode`s before and after. If the new code was not in the before-set → trigger milestone. The "before" set is derived from the @Query result available at the call site — `Set(visitedPlaces.compactMap { $0.stateCode })`.

```swift
// Source: project pattern — TrackingView.onChange uses same Set comparison
let codesBefore = Set(visitedPlaces.compactMap { $0.stateCode }.filter { !$0.isEmpty })
markVisited(place)  // mutates @Model
let newCode = place.stateCode
let isMilestone = newCode != nil && !codesBefore.contains(newCode!)
```

### Pattern 7: First-Launch Import Onboarding

**What:** A lightweight tip card embedded in the Places tab empty state (first launch only). Controlled by a single `@AppStorage("hasSeenImportTip") var hasSeenImportTip: Bool = false`. Shown when `allPlaces.isEmpty && !hasSeenImportTip`. On "Got it" → set flag true, card disappears.

**Why this surface:** The empty state is already shown for new users (zero saved places). It is the natural moment to teach the share-sheet import path without interrupting the capture flow for returning users.

```swift
// Source: project pattern — PlacesView empty state (existing)
// AppStorage key naming follows project convention (camelCase, no prefix)
@AppStorage("hasSeenImportTip") private var hasSeenImportTip: Bool = false

// In PlacesView.body, inside the `allPlaces.isEmpty` branch:
if !hasSeenImportTip {
    ImportTipCard {
        hasSeenImportTip = true
    }
}
```

### Anti-Patterns to Avoid

- **Calling `localizedStandardContains` on `String?` in `#Predicate`:** Does not compile. Must unwrap via `place.region != nil && place.region!.localizedStandardContains(text)`.
- **Cluster annotations at all zoom levels:** D-05 is a scoped exception. `Annotation` only when `span.latitudeDelta > threshold` AND cluster count is small (~≤20). Do NOT replace all `Marker` pins with `Annotation` — 500-pin performance guarantee was earned with Marker.
- **Deriving chips inside `#Predicate`:** Chip derivation is a post-fetch in-memory pass (same as viewport filtering pattern). Never filter on a computed property inside `#Predicate`.
- **Writing `regionFilter` into UserDefaults / @AppStorage:** FilterState is deliberately session-scoped with no persistence backing. The region filter resets on each launch — this is the documented design (FilterState.swift header comment).
- **Using `Color.black.opacity()` overlays in CelebrationOverlay:** The token sweep targets this exact pattern. The overlay background must use a theme token (e.g., `theme.colors.textPrimary.opacity(0.35)` — or add a new `overlay` token if needed).
- **Sensory feedback in a non-SwiftUI context:** `.sensoryFeedback` is a SwiftUI view modifier. It cannot be triggered from a `@ModelActor` or background task. The trigger must happen in a `@MainActor` SwiftUI view.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Haptic feedback | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` | `.sensoryFeedback(.success, trigger:)` SwiftUI modifier | `.sensoryFeedback` is the SwiftUI 17+ declarative API; UIKit generators require UIViewRepresentable boilerplate |
| Search bar with custom field | Custom `TextField` + focus management | `.searchable(text:placement:prompt:)` modifier | System `.searchable` handles keyboard, cancel button, and placement; patching with `.tint` and `.background` on the field gives theme compliance without the rebuild cost |
| Geographic bounding box | Custom lat/lon math from scratch | Reuse `filterByViewport(_:minLat:maxLat:minLon:maxLon:)` free function | Already ship-tested (ViewportPredicateTests), handles antimeridian (WR-03); extend rather than duplicate |
| Display-name lookup for chips | Hard-coded dictionary in the new file | `RegionCatalog.geoJSONStateName(forCode:)` / `.geoJSONCountryName(forCode:)` | RegionCatalog is the single source of truth; duplicating it creates a sync hazard |
| Camera region for chip tap | Manual span arithmetic | `MKCoordinateRegion(center:span:)` from bounding box of filtered places | Reuse the exact MKCoordinateRegion pattern already used in `onMapCameraChange` |

**Key insight:** Every non-trivial capability in this phase has a predecessor in the codebase. The work is composition and extension, not greenfield.

---

## Runtime State Inventory

Step 2.5 SKIPPED — this is a pure UI/feature-addition phase. No rename, refactor, or migration. SchemaV4 stays frozen; additive optional fields are only added if explicitly identified (none needed this phase).

---

## Environment Availability Audit

Step 2.6: All dependencies are the same iOS 26 SDK already used by the project. No new external tools, services, or CLIs.

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| SwiftUI `.sensoryFeedback` | Celebration haptic (D-13) | ✓ | iOS 17+ | Omit haptic on < iOS 17 — not relevant (project targets iOS 26) |
| SwiftUI `.searchable` | Places search (D-11) | ✓ | iOS 15+ | N/A — project targets iOS 26 |
| `@AppStorage` | Import onboarding flag | ✓ | iOS 14+ | N/A |
| `MKCoordinateRegion` | Camera jump + cluster bounds | ✓ | MapKit | N/A |

**Missing dependencies with no fallback:** none
**Missing dependencies with fallback:** none

---

## Common Pitfalls

### Pitfall 1: `#Predicate` Optional String Crash
**What goes wrong:** `place.region.localizedStandardContains(text)` does not compile inside `#Predicate` when `region` is `String?`. The compiler rejects optional method calls.
**Why it happens:** SwiftData's macro-based predicate builder has a limited subset of Swift expressions. Optional chaining and `.map` are not in that subset.
**How to avoid:** Use the pattern `(place.region != nil && place.region!.localizedStandardContains(text))` — force-unwrap is safe here because it is guarded by the nil check in the same expression.
**Warning signs:** Compile-time error mentioning "Predicate" or "unsupported expression."

### Pitfall 2: Cluster Annotation Breaking MAP-08
**What goes wrong:** Accidentally rendering all 500+ places as `Annotation` views instead of `Marker`, causing dropped frames and breaking the architectural constraint.
**Why it happens:** The scoped exception (D-05) is easy to misread as "Annotation is now allowed." It is only allowed for cluster bubbles at low zoom, when the count of on-screen annotations is small.
**How to avoid:** The implementation MUST branch on zoom level: when `span.latitudeDelta <= threshold`, emit `Marker` pins from the @Query result. When `> threshold`, emit `Annotation` cluster bubbles from the computed cluster array. Never mix: in the low-zoom branch, the @Query Marker loop is suppressed entirely.
**Warning signs:** Janky scrolling or frame drops with 500 test places on simulator.

### Pitfall 3: FilterState Capture Before #Predicate
**What goes wrong:** Reading `filterState.regionFilter?.stateCode` directly inside `#Predicate` causes a runtime crash — `@Observable` property access inside a macro-compiled expression is not supported.
**Why it happens:** `#Predicate` is evaluated by SwiftData, not by Swift's observation mechanism. Same pitfall documented in existing RESEARCH.md files (Pitfall 3).
**How to avoid:** Same pattern as `FilteredPlaceListContent` today — capture ALL needed values as local `let` constants before constructing `_places = Query(filter: #Predicate...)`:
```swift
let regionStateCode = filterState.regionFilter?.stateCode
let regionCountryCode = filterState.regionFilter?.countryCode
let searchText = filterState.searchText
```
**Warning signs:** EXC_BAD_ACCESS or "observable accessed outside observation context" at runtime.

### Pitfall 4: Milestone Detection "Before" Set Must Be Captured Before Mutation
**What goes wrong:** Capturing `stateCode`s AFTER calling `markVisited()` means the new code is already in the set — `isMilestone` is always false.
**Why it happens:** `markVisited` mutates the `@Model` in place; the @Query result updates on the next RunLoop cycle, but in-memory the mutation is immediate.
**How to avoid:** Snapshot the `codesBefore` Set from the current `visitedPlaces` query result BEFORE calling `markVisited`. Pattern:
```swift
let codesBefore = Set(visitedPlaces.compactMap(\.stateCode))
markVisited(place)
let isNewState = place.stateCode.map { !codesBefore.contains($0) } ?? false
```
**Warning signs:** Passport stamp never appears, or appears on every mark-visited regardless of state.

### Pitfall 5: Cluster Recompute on Every Render
**What goes wrong:** Cluster geometry is computed in `body` or inside a `ForEach`, triggering every render cycle.
**Why it happens:** Expensive in-memory computation (iterating 500 places) blocks the main thread if not memoized.
**How to avoid:** Store computed clusters in `@State private var clusters: [PlaceCluster] = []`. Recompute only inside `onMapCameraChange(frequency: .onEnd)` (D-07 is already enforced by the existing throttle). For the initial render, compute in `.task` or `.onAppear`.
**Warning signs:** Laggy map interaction even at low place counts.

### Pitfall 6: `.searchable` Placement Fighting the Bottom Sheet
**What goes wrong:** `.searchable` in `PlacesView` with default placement creates a search bar inside the navigation bar, which is correct for the Places tab. But if `.searchable` is accidentally added to `SavedPlacesMapView` (which has `.toolbarVisibility(.hidden, for: .navigationBar)`), it vanishes.
**Why it happens:** The map tab hides its navigation bar; `.searchable` has no visible placement there.
**How to avoid:** `.searchable` only in `PlacesView` (which has a visible NavigationStack title). The map tab's search is not in scope.
**Warning signs:** Search bar invisible on simulator.

### Pitfall 7: `@AppStorage` Key Collision
**What goes wrong:** Using the same `@AppStorage` key string in two views creates a shared state that can reset unexpectedly.
**Why it happens:** `@AppStorage` is keyed by a raw string — no compiler protection against duplicates.
**How to avoid:** Define the onboarding key as a `static let` constant in one place (e.g., `FilterState` or a `AppStorageKeys` enum) and reference it everywhere.

---

## Token Violation Inventory (P2 Item 6)

Full audit from grep and Phase 8 UX audit. These are the exact violations to fix in the token sweep wave.

### Hard-coded Colors

| File | Line(s) | Violation | Token Replacement |
|------|---------|-----------|-------------------|
| `ItineraryDraftView.swift` | 298, 302 | `.tint(.white)`, `.foregroundStyle(.white)` | `theme.colors.background` (on accent-colored button) |
| `TripDetailView.swift` | 162, 166 | `.tint(.white)`, `.foregroundStyle(.white)` | `theme.colors.background` |
| `MultiDaySetupView.swift` | 389, 393 | `.tint(.white)`, `.foregroundStyle(.white)` | `theme.colors.background` |
| `MultiDaySetupView.swift` | 419 | `Color.black.opacity(0.3)` | `theme.colors.textPrimary.opacity(0.3)` (or add `overlayScrim` token) |
| `DayTripSetupView.swift` | 144 | `Color.black.opacity(0.3)` | Same as above |
| `PlannerView.swift` | 90 | `.foregroundStyle(.white)` | `theme.colors.background` |
| `SavedPlacesMapView.swift` | 339 | `.shadow(color: .black.opacity(0.2), ...)` | `.black.opacity()` shadows are conventional and acceptable — leave or add `shadowColor` token |

**Note on `.white` / `.black` in shadows:** The project convention treats `shadow(color: .black.opacity(...))` as acceptable for drop-shadows (not a semantic UI color). The "~11 color violations" from the audit refers to foreground/tint/fill uses, not shadows.

### Hard-coded Fonts

| File | Line(s) | Violation | Token Replacement |
|------|---------|-----------|-------------------|
| `TripDetailView.swift` | 349 | `.font(.system(size: 12, weight: .bold))` | `theme.typography.caption` |
| `MultiDaySetupView.swift` | 339, 342 | `.font(.system(size: 20))`, `.font(.system(size: 16))` | `theme.typography.title` / `theme.typography.body` |
| `PlannerView.swift` | 70 | `.font(.system(size: 52))` | `theme.typography.largeTitle` or a new `displayTitle` token at size 52 |
| `Components/DaySection.swift` | 94 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `Components/ItineraryStopRow.swift` | 46 | `.font(.system(size: 16))` | `theme.typography.body` |
| `Components/TripCardView.swift` | 32 | `.font(.system(size: 20))` | `theme.typography.title` |
| `AddPlaceConfirmView.swift` | 244 | `.font(.system(size: 14, weight: .regular))` | `theme.typography.caption` |
| `ImportConfirmView.swift` | 171, 213, 463 | `.font(.system(size: 13))`, `.font(.system(size: 12))`, `.font(.system(size: 14))` | `theme.typography.caption` |
| `PlaceDetailView.swift` | 251 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `PlacesView.swift` | 33, 157 | `.font(.system(size: 48))` (empty state icon) | No token exists for 48pt icons — add `iconSize: CGFloat = 48` to `ThemeSpacing` or use `.font(.system(size: 48))` with a comment marking it as intentional icon size |
| `Map/SavedPlacesMapView.swift` | 352 | `.font(.system(size: 20, weight: .medium))` (pill icon) | `theme.typography.title` |
| `Map/FilterChipRow.swift` | 47, 181 | `.font(.system(size: 14))` | `theme.typography.caption` |
| `Tracking/TrailsListView.swift` | 54, 98 | `.font(.system(size: 48))`, `.font(.system(size: 18))` | Icon size (acceptable) / `theme.typography.headline` |
| `Map/PlaceCardView.swift` | 18 | `.font(.system(size: 20))` | `theme.typography.title` |
| `Tracking/ParksListView.swift` | 49, 98 | `.font(.system(size: 36))`, `.font(.system(size: 48))` | Icon sizes — acceptable with comment |

**Observation:** Icon-only usages of `.font(.system(size: 48))` are common in SF Symbol empty states. The project has no `iconSize` token. Either add one to `ThemeSpacing` or mark these explicitly acceptable with a comment. The audit's "~12 font violations" counts all `.font(.system(size:))` usages including icon-only ones — the planner should split into "semantic text tokens" (must fix) vs. "icon sizes" (acceptable with comment).

**Net actionable font fixes:** 10 semantic text violations across Planner + Map/FilterChipRow + PlaceDetailView + TrailsListView. 4–5 icon-size usages that need comment or new token.

---

## Code Examples

### .searchable Theme Patching

```swift
// Source: Apple Developer docs + PlaceSearchView.swift existing pattern [ASSUMED]
// .searchable with token-compliant styling
.searchable(
    text: $filterState.searchText,
    placement: .navigationBarDrawer(displayMode: .always),
    prompt: "Search places"
)
.tint(theme.colors.accent)
// Note: .searchable does not expose a backgroundColor modifier directly.
// The search field background follows the List/scrollContentBackground color.
// Set .scrollContentBackground(.hidden) + .background(theme.colors.background)
// on the List to pull the search field into the themed background.
```

### Region Camera Jump

```swift
// Source: project — SavedPlacesMapView.swift $cameraPosition pattern [VERIFIED: codebase]
// Jump camera to region bounding box on chip tap
func cameraRegion(for places: [SavedPlace]) -> MKCoordinateRegion? {
    let coords = places.compactMap { $0.coordinate }
    guard !coords.isEmpty else { return nil }
    let minLat = coords.map(\.latitude).min()!
    let maxLat = coords.map(\.latitude).max()!
    let minLon = coords.map(\.longitude).min()!
    let maxLon = coords.map(\.longitude).max()!
    let center = CLLocationCoordinate2D(
        latitude: (minLat + maxLat) / 2,
        longitude: (minLon + maxLon) / 2
    )
    // Add 20% padding
    let span = MKCoordinateSpan(
        latitudeDelta: (maxLat - minLat) * 1.2 + 0.5,
        longitudeDelta: (maxLon - minLon) * 1.2 + 0.5
    )
    return MKCoordinateRegion(center: center, span: span)
}

// In view:
if let region = cameraRegion(for: placesForChip) {
    withAnimation { cameraPosition = .region(region) }
}
```

### Dismissible Filter Pill

```swift
// Source: project — FilterChipRow.swift existing chip pattern [VERIFIED: codebase]
// Filter pill overlaid on both tabs when regionFilter is active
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

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| Free-text `region` string for geographic identity | Canonical `stateCode`/`countryCode` + descriptive `region` | Phase 8 | Chips key off canonical; sections show descriptive — D-01/D-10 split is already designed |
| `CLGeocoder` | `MKReverseGeocodingRequest` | iOS 26 / Phase 8 | Already migrated in RegionResolver.swift |
| UIKit `UIImpactFeedbackGenerator` | SwiftUI `.sensoryFeedback` modifier | iOS 17 | `.sensoryFeedback(.success, trigger:)` is the project-appropriate API |
| No haptics anywhere in app | `.sensoryFeedback` introduced this phase | Phase 9 | Centralize in `CelebrationOverlay` to keep all four surfaces consistent |

**Deprecated/outdated:**
- Free-text `region` as a geographic key: correct approach is `stateCode`/`countryCode`. (Phase 8 fixed this; Phase 9 leverages it.)

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `.sensoryFeedback(.success, trigger:)` is the correct SwiftUI 17+ API signature | Code Examples / Pattern 6 | Compile error if API name differs; check Xcode autocomplete at implementation |
| A2 | `span.latitudeDelta > 10.0` is a reasonable cluster/pin zoom threshold | Pattern 3 | Wrong threshold = cluster bubbles appear at too fine a zoom or too coarse; tuneable constant, not a hard requirement |
| A3 | Icon-only `.font(.system(size: 48))` usages in empty states are acceptable with a comment | Token Violation Inventory | Planner may choose to add a `ThemeSpacing.iconLarge` token instead — either approach is valid |
| A4 | `@AppStorage("hasSeenImportTip")` is an appropriate onboarding persistence mechanism | Pattern 7 | If preferences are reset on reinstall (UserDefaults) that is acceptable behavior for a first-launch tip |
| A5 | `CelebrationOverlay` as a single shared component consumed by all four mark-visited surfaces | Architecture Patterns | Planner may choose a `ViewModifier` pattern instead; both are valid as long as all four surfaces are consistent |

---

## Open Questions (RESOLVED)

1. **`ThemeSpacing.iconLarge` token**
   - RESOLVED: Add `iconLarge: CGFloat = 48` and `iconSmall: CGFloat = 20` to `ThemeSpacing.standard` in Wave 1. Plan 09-01 adds both tokens to `Theme.swift`; plan 09-06 adopts them across empty-state icons (PlacesView, TrailsListView, ParksListView → `iconLarge`) and the SavedPlacesMapView pill icon (→ `iconSmall`). Keeps the "no hard-coded sizes" rule clean and makes future icon size changes a one-line edit.
   - What we know: 5+ empty states use `.font(.system(size: 48))` for SF Symbol icons; no theme token exists at that size.
   - What's unclear: Should the planner add a new token (e.g., `ThemeSpacing.iconLarge: CGFloat = 48`) or mark these as intentional icon sizes with a comment?
   - Recommendation: Add `iconLarge: CGFloat = 48` and `iconSmall: CGFloat = 20` to `ThemeSpacing.standard`. Keeps the "no hard-coded sizes" rule clean and makes future icon size changes a one-line edit.

2. **`PlannerView` large icon size 52**
   - RESOLVED: 52pt is intentional visual differentiation for the Planner hero icon and is kept as-is. Plan 09-06 Task 1 leaves `PlannerView.swift:70` at size 52 and adds an `// intentional: hero icon, deliberately larger than iconLarge` comment (acceptance criterion greps for `// intentional` in PlannerView). It is deliberately one step above the 48pt `iconLarge` empty-state standard, so it is not rounded down.
   - What we know: `PlannerView.swift:70` uses `.font(.system(size: 52))` — slightly larger than the 48pt empty-state standard.
   - What's unclear: Is 52pt intentional visual differentiation for the Planner hero icon?
   - Recommendation: Audit the visual context. If the icon is the hero of an empty-state screen, 52pt is defensible; mark it with a comment. Otherwise round to 48 and use `iconLarge`.

3. **Cluster zoom threshold verification**
   - RESOLVED: Ship `span.latitudeDelta > 10.0` as the starting threshold, defined as `private let clusterZoomThreshold: CLLocationDegrees = 10.0` in `SavedPlacesMapView` (plan 09-02, not an inline magic number). The value is not locked — the phase's human UAT step must include visual QA on the simulator with ~500 test places across Utah/PNW/Iceland and adjusting the constant if bubbles appear at too fine or too coarse a zoom. Tracked as a manual verification in VALIDATION.md.
   - What we know: `span.latitudeDelta > 10.0` is a reasonable starting point for country/state-level zoom.
   - What's unclear: Exact threshold needs visual QA on simulator with 500 test places across Utah/PNW/Iceland.
   - Recommendation: Define as `private let clusterZoomThreshold: CLLocationDegrees = 10.0` in `SavedPlacesMapView`. Not a locked value — human UAT should include adjusting it.

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (swift-testing) |
| Config file | None (Xcode scheme discovers tests) |
| Quick run command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:TripTrackerTests/RegionBrowserTests 2>&1 | tail -20` |
| Full suite command | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' 2>&1 | tail -30` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| P2-1 | `deriveChips(from:)` returns canonical chips sorted alphabetically | unit | `…/RegionBrowserTests` | ❌ Wave 0 |
| P2-1 | `deriveChips` excludes nil-code places from chip list | unit | `…/RegionBrowserTests` | ❌ Wave 0 |
| P2-1 | `CanonicalRegion` equality (stateCode-keyed) | unit | `…/RegionBrowserTests` | ❌ Wave 0 |
| P2-2 | `computeClusters` returns no clusters when span below threshold | unit | `…/ClusterBubbleTests` | ❌ Wave 0 |
| P2-2 | `computeClusters` groups nearby places into one cluster | unit | `…/ClusterBubbleTests` | ❌ Wave 0 |
| P2-2 | `computeClusters` returns correct center and count | unit | `…/ClusterBubbleTests` | ❌ Wave 0 |
| P2-3 | Search predicate matches name substring | unit | `…/PlacesSearchTests` | ❌ Wave 0 |
| P2-3 | Search predicate matches region substring | unit | `…/PlacesSearchTests` | ❌ Wave 0 |
| P2-3 | Search predicate is case-insensitive | unit | `…/PlacesSearchTests` | ❌ Wave 0 |
| P2-3 | Region grouping puts nil-region places in fallback section | unit | `…/PlacesSearchTests` | ❌ Wave 0 |
| P2-4 | Milestone detection: `isNewState` true when stateCode not in before-set | unit | `…/CelebrationTests` | ❌ Wave 0 |
| P2-4 | Milestone detection: `isNewState` false when stateCode already in before-set | unit | `…/CelebrationTests` | ❌ Wave 0 |
| P2-5 | `hasSeenImportTip` flag defaults false; flips true on dismiss | manual (UI state) | — | manual-only |
| P2-6 | No `.white`/`.black` foreground in Features/ after sweep | static (grep) | `grep -rn "\.white\|\.black" TripTracker/Features/ --include="*.swift" \| grep -v "opacity\|shadow\|//"`  | manual verify |

### Sampling Rate

- **Per task commit:** Run the specific test suite for the feature being committed
- **Per wave merge:** `xcodebuild test -scheme TripTracker …` full suite
- **Phase gate:** Full suite green before `/gsd:verify-work`

### Wave 0 Gaps

- [ ] `TripTrackerTests/RegionBrowserTests/RegionBrowserTests.swift` — covers P2-1 chip derivation
- [ ] `TripTrackerTests/RegionBrowserTests/ClusterBubbleTests.swift` — covers P2-2 cluster geometry
- [ ] `TripTrackerTests/PlacesTests/PlacesSearchTests.swift` — covers P2-3 search + grouping
- [ ] `TripTrackerTests/TrackingTests/CelebrationTests.swift` — covers P2-4 milestone detection

All four test files follow the `@MainActor struct …Tests` + `makeContainer()` pattern established in `MarkVisitedTests.swift`, `RegionHeaderTests.swift`, etc.

---

## Security Domain

**`security_enforcement` not explicitly false in config** — section included.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | N/A (no new auth surface) |
| V3 Session Management | no | N/A |
| V4 Access Control | no | N/A |
| V5 Input Validation | yes (search text) | `localizedStandardContains` is read-only query; search text never persisted or executed — no injection risk |
| V6 Cryptography | no | N/A |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Search text injection into #Predicate | Tampering | `#Predicate` is a compile-time macro; the text is passed as a value parameter, not interpolated into a query string — no SQL injection vector |
| `@AppStorage` key guessing | Information Disclosure | Key is not a secret; `hasSeenImportTip` has no security implication |
| Celebration overlay covering destructive UI | Spoofing | Auto-dismiss after 2.5s; tap-to-dismiss; no interactive buttons behind overlay |

---

## Sources

### Primary (HIGH confidence)

- `TripTracker/Core/FilterState.swift` — existing @Observable structure; Phase 9 extends it [VERIFIED: codebase]
- `TripTracker/Services/RegionResolver.swift` — `RegionCatalog` chip derivation source of truth [VERIFIED: codebase]
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — camera, `onMapCameraChange`, `RegionHeaderOverlay`, existing patterns [VERIFIED: codebase]
- `TripTracker/Features/Places/PlacesView.swift` — `FilteredPlaceListContent` #Predicate pattern [VERIFIED: codebase]
- `TripTracker/Features/Tracking/TrackingStats.swift` — `markVisited`/`unmarkVisited` free functions; Set-dedup pattern [VERIFIED: codebase]
- `TripTracker/Features/Tracking/TrackingView.swift` — `accessibilityReduceMotion` guard pattern; milestone detection analogue [VERIFIED: codebase]
- `.planning/phases/08-ux-repair/08-UX-AUDIT.md` — authoritative token violation list [VERIFIED: codebase]
- `.planning/phases/09-region-experience-premium-polish/09-CONTEXT.md` — all D-01 through D-15 decisions [VERIFIED: codebase]

### Secondary (MEDIUM confidence)

- `.sensoryFeedback(.success, trigger:)` API — confirmed as SwiftUI 17+ modifier from project codebase patterns and general iOS 17 knowledge; exact parameter label verified at implementation [ASSUMED: A1]
- `#Predicate` optional-unwrap restriction — confirmed by multiple existing RESEARCH.md Pitfall 3 notes in this project; behavior is consistent [VERIFIED: codebase prior art]

### Tertiary (LOW confidence)

- None — all findings are codebase-grounded or from locked CONTEXT.md decisions.

---

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — no new packages; all APIs are present in the project
- Architecture: HIGH — patterns derived directly from existing working code
- Pitfalls: HIGH — derived from documented bugs in Phase 7/8 and RESEARCH.md prior art
- Token violations: HIGH — full grep audit performed; exact file:line references provided

**Research date:** 2026-07-05
**Valid until:** 2026-08-05 (stable SDK; only risk is a WWDC26 breaking change to SwiftData #Predicate — not expected)
