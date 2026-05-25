# Phase 2: Core Save Loop - Context

**Gathered:** 2026-05-25
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 2 delivers the central product interaction end-to-end: users can manually save places via a fast search-first form, browse them on a full-bleed map with viewport-based geographic filtering and themed type/priority chips in a bottom sheet, view the same filtered list on the Places tab, tap any pin to see a peek card and navigate to an inline-editable detail screen, mark places visited, detect potential duplicates at ~500m, and control the app theme from Settings.

**Requirements covered:** PLACE-01, PLACE-02, PLACE-03, PLACE-04, PLACE-05, PLACE-06, PLACE-07, MAP-01, MAP-02, MAP-03, MAP-04, MAP-05, MAP-06, MAP-07, MAP-08, SETT-01, SETT-04, SETT-05

</domain>

<decisions>
## Implementation Decisions

### Location Capture (Add Place Form)
- **D-01:** Location entry is **search-first via `MKLocalSearch`** — user types a name or address, candidates are returned, user taps one to lock coordinates. The search result auto-fills `locality`, `region`, and `country` from the `MKMapItem`. No map pin picker in Phase 2.
- **D-02:** The **Add Place form is minimal: Name + Type only** at save time. Priority, notes, source URL, and all other fields are editable later in the Place Detail screen. This keeps the capture flow under 3 taps and satisfies the "capture must be fast" constraint.
- **D-03:** **"Use Current Location" appears as the first row** in the MKLocalSearch results list when the search field is empty or first focused. One tap fills coordinates from GPS. This is the sole current-location entry point in Phase 2 — not a separate button.

### Map + Bottom Sheet Architecture
- **D-04:** The geographic filter is **viewport-automatic** — as the user pans or zooms the map, the bottom sheet list updates to show only pins currently visible in the map region. No "Search this area" button. The map viewport IS the filter. Uses `onMapCameraChange` to observe region changes.
- **D-05:** The Map tab bottom sheet has **two states only: Peek and Full**. Peek (~25% height) always shows the sheet header (filter chips + place count + edge of first card). Full (~80%) shows the scrollable place list. No intermediate half-state.
- **D-06:** **Type chips and priority/visited toggles live inside the sheet header**, always visible in the peek state. Type chips scroll horizontally. A "Filters" pill at the right end of the chip row reveals priority and visited/unvisited toggles. Chips do NOT float over the map surface.
- **D-07:** **Filter state is shared** across the Map and Places tabs via a single `@Observable FilterState` injected at the root level. Changing a filter on the map immediately reflects in the Places list and vice versa — no navigation required.

### Peek Card vs Place Detail
- **D-08:** The **peek card** (shown when tapping a map pin) displays: place name, type icon, priority dot, visited/want-to-go status badge. No notes, no address. Tapping the card navigates to full Place Detail. Matches the AllTrails callout pattern.
- **D-09:** **Place Detail is fully inline-editable** — all fields (name, type, priority, status, locality, notes, source URL, dates) are shown and tappable to enter edit mode inline. No separate "Edit" sheet or mode. SwiftData persists on every change. Delete is accessible from Place Detail (swipe or trailing menu).
- **D-10:** In the **Places list tab, tapping a row goes directly to Place Detail** — no intermediate peek card. List rows show: name, type icon, priority dot, status badge (same info as the peek card, in list-row format).

### Add Place Entry Points
- **D-11:** **Two entry points for Add Place**: (1) a floating FAB on the Map tab, (2) a `+` button in the navigation bar of the Places tab. Both open the same Add Place sheet. `Features/Capture/` is the code home for this flow — no dedicated "Capture" tab in the UI.
- **D-12:** The **Home tab stays as a placeholder stub** in Phase 2 (`ContentUnavailableView`). Its identity is defined in a later phase.
- **D-13:** Add Place presents as a **`.sheet()`** — slides up over the active tab. Not a `.fullScreenCover`. Swipe-dismissible.

### Custom UI Styling
- **D-14:** **Bottom sheets / drawers are custom-styled**: custom drag handle, themed background color, corner radius matching the active `Theme` — not the default UIKit gray detent style. This applies to the Add Place sheet, the peek card, and the map bottom sheet.
- **D-15:** **Segmented pickers and toggle pills are custom-styled**: type filter chips, priority toggle, and visited/unvisited toggle use custom-drawn components — not `UISegmentedControl` or the system gray pill style. Native alerts and form pickers are acceptable for Phase 2.

### Pins & Visual Distinction (locked from STATE.md)
- **D-16:** All pins use `Marker` (system-drawn), **never custom SwiftUI `Annotation`** — mandatory for 500+ pin performance (MAP-08). Visited and want-to-go pins are visually distinct via `Marker` tint color or system symbol only.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project Requirements & Scope
- `.planning/REQUIREMENTS.md` — PLACE-01–07, MAP-01–08, SETT-01, SETT-04, SETT-05 with acceptance criteria
- `.planning/ROADMAP.md` §Phase 2 — Phase goal, success criteria (6 criteria), dependencies

### Existing Schema & Models
- `TripTracker/Models/SchemaV1.swift` — `SavedPlace` model with all field names (CRITICAL: field names are permanent once CloudKit-synced). Note the `@Attribute(.unique)` removal and required property-level defaults for CloudKit.
- `TripTracker/Models/PlaceEnums.swift` — `PlaceType`, `PlaceSourceKind`, `PlacePriority`, `PlaceStatus` — use exact rawValues, do not add cases without a schema version bump.

### Architecture & Patterns (Phase 1 deliverables)
- `TripTracker/Core/SyncStatusManager.swift` — `@Observable` pattern to mirror for `FilterState`
- `TripTracker/App/RootView.swift` — tab shell injection point; `FilterState` must be injected here via `.environment()`
- `TripTracker/App/TripTrackerApp.swift` — `ModelConfiguration(cloudKitDatabase: .automatic)` setup; do not change the container shape
- `TripTracker/Theme/ThemeManager.swift` — `@Observable`, `@AppStorage`-backed; the pattern for all shared @Observable objects

### Tech Stack
- `CLAUDE.md` §1 Tech/architecture — `Marker` not `Annotation`, `MKLocalSearch` for geocoding, `MKGeocodingRequest` (not deprecated `CLGeocoder`) for iOS 26, MapKit for all map UI, SwiftData for persistence
- `CLAUDE.md` §Project §Technology Stack — MapKit SwiftUI confirmed APIs: `Map`, `Marker`, `onMapCameraChange`, `MapCameraPosition`

### Design Direction
- `.planning/PROJECT.md` §Design Direction — full-bleed hero + bottom sheet (primary UI pattern), AllTrails map-first model, dark adventure palettes, minimal floating controls
- `UiInspo/` — AllTrails iOS 26, Flighty iOS 12, Tesla iOS 9 reference screenshots (full-bleed map, bottom sheet, dark premium aesthetic)

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `ThemeManager` (`@Observable`, `@AppStorage`-backed, `.environment()` injection): Mirror this exact pattern for `FilterState` — `@Observable` class, injected via `.environment()` in `RootView`.
- `Theme` struct + `ThemePreset` + `ThemeManager`: Phase 2's custom-styled bottom sheets and chip pickers should pull colors, corner radii, and typography tokens from the active `Theme` — never hard-code values.
- `SyncStatusManager` `.overlay(alignment: .top)` pattern in `RootView`: The FAB on the Map tab should also be a `.overlay` on the map view — not inside the sheet.
- `ThemePicker` in `TripTracker/Theme/ThemePicker.swift`: The Settings theme picker (SETT-01) already exists; Phase 2 just needs to wire it into `SettingsView`.

### Established Patterns
- **Raw-string enum fields** (`typeRaw: String` + computed `var type: PlaceType`): ALL new `@Model` fields must follow this pattern for CloudKit safety. Do not store enum values directly.
- **Property-level default values** on `@Model` fields: REQUIRED for CloudKit. Every new `@Model` property must have a default value at the property declaration (not just in init).
- **`@Observable` + `@AppStorage`**: Preferred pattern for shared state objects (ThemeManager, SyncStatusManager). FilterState follows this pattern but does NOT need `@AppStorage` — it's session-only state.

### Integration Points
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — currently a `ContentUnavailableView` stub; Phase 2 replaces this with the full `Map` + bottom sheet implementation.
- `TripTracker/Features/Places/PlacesView.swift` — currently a stub; Phase 2 adds the filtered list view + navigation to Place Detail.
- `TripTracker/Features/Settings/SettingsView.swift` — currently a stub; Phase 2 adds theme picker (reusing `ThemePicker`) and location permission copy (SETT-04).
- `TripTracker/Features/Capture/` — currently an empty directory; Phase 2 adds `AddPlaceView.swift`, `PlaceSearchView.swift`, and `AddPlaceViewModel.swift` here.
- `TripTracker/App/RootView.swift` — `FilterState` environment injection point; FAB overlay goes on the Map tab content, not on RootView itself.

</code_context>

<specifics>
## Specific Ideas

- The Add Place sheet flow: user taps FAB → sheet opens with a `PlaceSearchView` (search field focused, "Use Current Location" as first row) → user selects a result → sheet transitions to a compact form with Name (pre-filled from search result) and Type picker → Save button → sheet dismisses and new pin appears on map.
- The bottom sheet peek state should show a pill handle at the top, then the horizontal chip row, then a "N places" count label, then the top edge of the first place card. This all fits in ~25% of screen height.
- Visited pins: use a distinct `Marker` tint (e.g., `theme.colors.accent` for want-to-go, a muted/gray-green for visited) rather than custom annotation views.
- Duplicate detection: check is run at the point of Save (not live as user types). If a duplicate is within ~500m, an in-context warning appears below the Save button in the form (not a native UIAlertController dialog) — "A place called [X] is [Nm] away. Save anyway?" with a "Save anyway" button and a "View existing" link.
- `FilterState` should hold: `selectedTypes: Set<PlaceType>`, `selectedPriorities: Set<PlacePriority>`, `showVisited: Bool`, `showUnvisited: Bool`. The map viewport filter (visible region) is separate — owned by `SavedPlacesMapView`, not `FilterState`.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 2-Core Save Loop*
*Context gathered: 2026-05-25*
