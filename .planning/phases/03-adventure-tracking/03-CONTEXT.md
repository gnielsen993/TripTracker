# Phase 3: Adventure Tracking - Context

**Gathered:** 2026-05-25
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 3 delivers the full adventure tracking experience, completely separate from the places pin map: a dramatic Flighty-style globe screen showing visited states/countries as teal polygon fills, national parks as pins on the globe, a parks checklist (NPS API sourced), a trails checklist (bundled JSON), a stats dashboard in a bottom sheet, and the "mark visited" interaction from Place Detail with a date picker.

**Requirements covered:** TRACK-01, TRACK-02, TRACK-03, TRACK-04, TRACK-05, TRACK-06, TRACK-07, TRACK-08

</domain>

<decisions>
## Implementation Decisions

### Fill Map Perspective & Style
- **D-01:** The fill map uses a **globe/3D camera** — `UIViewRepresentable` wrapper around `MKMapView` with `.globe` camera type. This is the primary direction; if globe navigation proves confusing or gesture conflicts with the bottom sheet are unresolvable, fall back to flat 2D `Map` view.
- **D-02:** The globe is **fully interactive** — pan, rotate, and zoom all enabled. No gesture restriction on the globe surface itself.
- **D-03:** Visited state/country polygons use a **fixed vivid teal/adventure green** fill color (~`#00C48C`) — not linked to the active ThemePreset. Consistent regardless of which theme the user has selected.

### National Parks on the Globe
- **D-04:** Visited national parks render as **`Marker` pins on the globe** using a leaf/tree SF Symbol (e.g., `leaf.fill` or `mountain.2.fill`). Consistent with MAP-08's Marker-only rule — no custom SwiftUI `Annotation` views.
- **D-05:** **Default state: visited parks only** shown as pins on the globe. A **"Show all parks" toggle** in the tracking screen's bottom sheet header reveals all ~400+ national parks (unvisited render as faint/gray `Marker` pins; visited render as teal).
- **D-06:** The "Show all parks" toggle lives in the **bottom sheet header** — same zone as the filter chips on the places map. Discoverable and in-context, not buried in Settings.

### Parks & Trails Data Model
- **D-07:** National parks list comes from the **NPS public API** (`developer.nps.gov`) — fetched on first launch and cached locally as SwiftData `NationalPark @Model` records. Authoritative, includes names, coordinates, park codes. Free, no auth required for basic queries.
- **D-08:** Completion tracking uses **new SwiftData `@Model` types**: `NationalPark`, `Trail`, and `CompletionRecord`. These are CloudKit-syncable and require a **schema version bump V1→V2** (additive lightweight migration). All new `@Model` properties follow the raw-string pattern and carry property-level defaults per Phase 1/2 established patterns.
- **D-09:** Trails/hikes list comes from **bundled JSON** for Phase 3 — a curated list of notable US hikes (no live API). Trails can be enriched from a live source in a later phase.

### Mark-Visited Interaction
- **D-10:** **Place Detail only** in Phase 3 — mark visited is initiated from the place detail screen, not from the peek card or tracking map. Peek card quick action is a future enhancement.
- **D-11:** UI: A **prominent "Mark as Visited" button** in Place Detail opens an **inline date picker defaulting to today**. Confirming sets `visitedAt` and flips `PlaceStatus` to `.visited`. SwiftData persists immediately.
- **D-12:** **Un-mark is supported but secondary/hidden** — the affordance lives in a contextual menu or swipe action in Place Detail, NOT as a primary button always visible. Users rarely need to un-mark, so it should not distract from the primary visited state display.

### Tracking Screen Layout
- **D-13:** (Carried from PROJECT.md Design Direction) The tracking screen is **full-screen globe hero + bottom sheet slides up**. Stats and checklists live in the sheet. The globe fills the entire screen behind the sheet in peek state.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Requirements & Phase Scope
- `.planning/REQUIREMENTS.md` — TRACK-01 through TRACK-08 with acceptance criteria
- `.planning/ROADMAP.md` §Phase 3 — Phase goal, 5 success criteria, dependencies

### Existing Schema (CRITICAL — field names are permanent once CloudKit-synced)
- `TripTracker/Models/SchemaV1.swift` — `SavedPlace` with `visitedAt: Date?` and `statusRaw: String` already present; V2 must add `NationalPark`, `Trail`, `CompletionRecord` as additive models
- `TripTracker/Models/PlaceEnums.swift` — `PlaceStatus` enum (`saved`, `visited`) — use exact rawValues, do not add cases without schema version bump

### Architecture & Patterns (Phase 1 + 2 deliverables)
- `TripTracker/App/TripTrackerApp.swift` — `ModelConfiguration(cloudKitDatabase: .automatic)` and `VersionedSchema` setup; schema version bump must happen here
- `TripTracker/Core/SyncStatusManager.swift` — `@Observable` pattern to follow for any new tracking state managers
- `TripTracker/App/RootView.swift` — injection point for any new `@Observable` environment objects
- `TripTracker/Theme/ThemeManager.swift` — `@Observable`, `@AppStorage`-backed; the canonical pattern for shared state

### Phase 2 Decisions That Apply Here
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — MAP-08 Marker-only rule enforced here; `TrackingMapView` must follow the same rule for park pins
- `.planning/phases/02-core-save-loop/02-CONTEXT.md` — D-09 (Place Detail is fully inline-editable; mark-visited button lives here), D-16 (Marker not Annotation)

### Design Direction
- `.planning/PROJECT.md` §Design Direction — full-bleed hero + bottom sheet (primary UI pattern), Flighty fill-map as the "wow" reference, dark premium aesthetic
- `UiInspo/` — Flighty iOS 12 reference screenshots (globe hero, sheet slides up for stats/lists)

### NPS API
- `developer.nps.gov` — NPS public API; `https://developer.nps.gov/api/v1/parks` returns park list with name, coordinates, park code, description; free for basic queries, no auth key required for low-volume use (register for key for production rate limit headroom)

### Tech Stack Constraints
- `CLAUDE.md` §1 Tech/architecture — `Marker` not `Annotation`, `MapPolygon` for polygon fills, `MKGeoJSONDecoder` for parsing bundled GeoJSON, no `.deleteRule: .deny` with CloudKit, Swift 6 strict concurrency

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `ThemeManager` (`@Observable`, `@AppStorage`-backed, `.environment()` injection): Mirror exact pattern for any new tracking state object (e.g., a `TrackingState` or `ParksManager` if needed).
- `TripTracker/Theme/` tokens (colors, corner radii, spacing): Use theme tokens for bottom sheet styling on the tracking screen — consistent with Phase 2 custom sheets.
- `SyncStatusManager` `.overlay(alignment: .top)` pattern: Same overlay approach for any tracking-specific banners (e.g., NPS API fetch state).

### Established Patterns (MUST follow)
- **Raw-string enum fields** (`typeRaw: String` + computed `var type: PlaceType`): ALL new `@Model` fields must follow this pattern for CloudKit safety.
- **Property-level default values** on `@Model` fields: REQUIRED for CloudKit. Every new `@Model` property must have a default value at the property declaration.
- **`@ModelActor` for background contexts**: NPS API fetch + SwiftData write must use `@ModelActor` — no main-actor SwiftData writes from background tasks.
- **`VersionedSchema` additive migration**: Adding `NationalPark`, `Trail`, `CompletionRecord` to V2 is a lightweight additive migration — no `MigrationStage` needed for purely additive changes (confirmed from Phase 1 CONTEXT.md learnings).

### Integration Points
- `TripTracker/Features/Tracking/` — currently an empty directory; Phase 3 adds `TrackingView.swift`, `TrackingMapView.swift` (globe UIViewRepresentable), `ParksListView.swift`, `TrailsListView.swift`, `StatsView.swift`
- `TripTracker/Features/Places/PlaceDetailView.swift` — Phase 3 adds the "Mark as Visited" button + date picker + hidden un-mark affordance here
- `TripTracker/Models/SchemaV1.swift` — Phase 3 creates `SchemaV2.swift` with the same `SavedPlace` V1 model plus new `NationalPark`, `Trail`, `CompletionRecord` models
- `TripTracker/App/TripTrackerApp.swift` — `VersionedSchema` array and `ModelContainer` must be updated to point to V2

</code_context>

<specifics>
## Specific Ideas

- **Globe UIViewRepresentable**: Wrap `MKMapView` with `mapType = .standard`, camera set to `.globe` perspective using `MKMapCamera` with a high altitude (~15,000 km) centered at 0,0 initially. Use `MKOverlayRenderer` with `MKPolygon` overlays for fills (or use the SwiftUI `Map` + `MapPolygon` wrapping approach inside the `UIViewRepresentable` if camera type permits — verify at implementation time).
- **GeoJSON approach**: Bundle Natural Earth Data shapefiles (public domain) converted to GeoJSON for world countries + US Census TIGER for US states. Use `MKGeoJSONDecoder` to parse → `MKPolygon` shapes → render as `MapPolygon` overlays. US states needed for state-level fill; world countries for country-level fill.
- **Tracking screen bottom sheet**: Same two-state structure as Map tab (Peek/Full). In Peek (~25% height): sheet header with stat chips (X places, Y states, Z parks) + "Show all parks" toggle. In Full (~80%): tabs or sections for Parks list, Trails list, full stats.
- **NPS API fetch**: On first launch of the tracking tab, show a loading state while fetching parks. Cache results in SwiftData. Subsequent launches use cached data. Consider a background refresh after 30 days.
- **CompletionRecord**: Shared model for both `SavedPlace` visit records and `NationalPark`/`Trail` completions. Fields: `visitedAt: Date`, `rating: Int?` (1-5 optional), `notes: String?`, `photosReference: [UUID]?`. Relationship: one-to-one with `SavedPlace` / `NationalPark` / `Trail` via optional back-reference.
- **Stats computation**: Counts are derived queries — `#Predicate<SavedPlace> { $0.statusRaw == "visited" }` count, distinct states from visited `SavedPlace` locality fields, distinct countries from visited `SavedPlace` country fields. Do NOT store aggregate counts — derive on demand from SwiftData queries.
- **Un-mark visited affordance**: In Place Detail, when a place has `PlaceStatus == .visited`, show the visited date prominently. The "Mark as Not Visited" option lives in a `...` menu (toolbar trailing) or as a destructive swipe action — not a visible button.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 3-Adventure Tracking*
*Context gathered: 2026-05-25*
