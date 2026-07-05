# Phase 9: Region Experience & Premium Polish - Context

**Gathered:** 2026-07-05
**Status:** Ready for planning

<domain>
## Phase Boundary

Give the core promise — "planning a trip to a region, instantly see only your pins there" — an explicit UI, and make the app's visual layer read premium. Six deliverables, sourced from 08-UX-AUDIT.md P2 items 1–6: (1) region browser / jump-to-region chips, (2) map density signal at country/state zoom, (3) Places list search + region grouping, (4) visited celebration moment, (5) theme-token cleanup incl. Planner Form restyle, (6) first-launch import onboarding.

No new product capabilities beyond these six. No schema-breaking change — SchemaV4 stays frozen (additive optional fields only, plan-less container). No social/sharing, no AI features, no monetization work.

</domain>

<decisions>
## Implementation Decisions

### Region browser (P2 item 1)
- **D-01:** UI form is a **horizontal chips rail floating on the map**, extending the existing `RegionHeaderOverlay` floating-element language. The map stays the hero; no bottom-sheet burial. Chip-vs-pin overlap near the top edge solved with offset/backdrop within theme tokens.
- **D-02:** Chip vocabulary is **canonical states/countries** derived from `stateCode`/`countryCode` (SchemaV4, added Phase 8), translated to display names via the existing RegionCatalog ("Utah", "Iceland"). The free-text `region` field is NOT the chip key — it was the documented root cause of the Phase 8 passport bug. Pre-Phase-8 places with nil codes need an explicit fallback so nothing is silently hidden from the browser.
- **D-03:** Tapping a chip does **camera jump + persistent region filter**: writes a region filter into the shared `FilterState`, shown as a **dismissible filter pill on both the Map and Places tabs**. Cleared on explicit dismiss or new chip selection. Camera-only was rejected — the core promise must survive a tab switch.

### Density signal (P2 item 2)
- **D-04:** **Grid-cluster count bubbles**: at low zoom, pins group into computed clusters rendered as themed count-bubble annotations; past a zoom threshold, real `Marker` pins return. Pure-computation approach — the places map stays SwiftUI `Map` (no UIViewRepresentable rewrite).
- **D-05:** **Scoped exception to D-16/MAP-08 (Marker-only):** custom SwiftUI `Annotation` views are permitted for **cluster bubbles only** — they render only at low zoom when total annotation count is small (~≤20), so the 500-pin 60fps rationale doesn't apply. Individual place pins remain `Marker`-only, always.
- **D-06:** Tapping a cluster bubble **zooms the camera into the cluster's bounds** — bubbles split into smaller clusters or real pins. No list-sheet behavior on cluster tap.
- **D-07:** Cluster recompute must be debounced — hang it off the existing `onMapCameraChange(frequency: .onEnd)` throttle; no per-frame bucketing.

### Places search & grouping (P2 item 3)
- **D-08:** Search scope is **name + region + locality** (OR of `localizedStandardContains` across the three fields in `#Predicate`). Notes deliberately excluded (false-positive noise).
- **D-09:** List structure is **region-grouped sections with count headers** (e.g. "Southern Utah (34)"), via an in-memory `Dictionary(grouping:)` pass after the `@Query` filter. Sections collapse naturally as search narrows.
- **D-10:** Section headers use the **descriptive `region` vocabulary** ("Southern Utah", "Pacific Northwest") — the trip-planning language the user saved under. Deliberate split: **chips = canonical, list sections = descriptive.** Places with empty `region` go in a fallback section (e.g. grouped under their canonical state name, or "Unsorted").
- **D-11:** Search UI is **native `.searchable` patched with theme tokens** (tint, search field background) to kill the stock-chrome seam. Escalate to a custom field only if the patched result still reads generic after visual QA.
- **D-12:** Search combines with existing `FilterState` chips using **AND semantics** — chips set the scope, search finds within it. Short-circuit the search branch when text is empty so performance is unchanged.

### Celebration moment (P2 item 4)
- **D-13:** **Tiered celebration.** Every mark-visited surface (PlaceDetailView, ParkDetailSheet, TrailDetailSheet, Planner "Mark Trip Complete") gets an inline spring animation + `.sensoryFeedback(.success)` haptic. The **full passport-stamp overlay is reserved for milestones: marking a National Park visited, and the first place visited in a new state/country.** The stamp stays earned; charter line ("motivate without becoming an achievement app") holds.
- **D-14:** **Passport bridge:** when a visit lights a new state/country fill, the celebration explicitly says so (e.g. "Utah added to your Passport" stamp/toast) — connecting the gesture to the Passport payoff without navigating there.
- **D-15:** Reduce Motion fallback is **crossfade + haptic only** (no motion), following the `@Environment(\.accessibilityReduceMotion)` guard pattern already established in TrackingView, SavedPlacesMapView, and ItineraryDraftView.

### Claude's Discretion
- **Theme-token cleanup (P2 item 6):** mechanical — eliminate the ~11 hard-coded color and ~12 hard-coded font usages in `Features/` (audit lists `.white` tints in Planner CTAs, `Color.black.opacity` overlays, `.red` in Settings, `.font(.system(size:))`); restyle Form-based Planner screens (Multi-Day setup) with theme tokens. 08-UX-AUDIT.md item 6 is the spec. Planner decides file-by-file approach.
- **Import onboarding (P2 item 5):** lightweight contextual approach, not a multi-page walkthrough — a first-launch moment that surfaces the TikTok/share-sheet import path, placed where it doesn't slow capture. Exact surface (empty-state education, one-time tip card, or brief sheet) is planner/researcher's call within theme tokens + Reduce Motion.
- Exact chip styling, cluster bubble styling, zoom threshold value, stamp animation design, toast mechanics — all within theme tokens.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase source of truth
- `.planning/phases/08-ux-repair/08-UX-AUDIT.md` §"P2 — Product gaps vs. the core promise" — the six items this phase implements; §"What's genuinely good (don't regress)" lists surfaces to protect (dark Dusk Places screen, capture speed, viewport filter).
- `.planning/ROADMAP.md` §"Phase 9: Region Experience & Premium Polish" — goal, success criteria 1–5.

### Project constraints
- `CLAUDE.md` — theme-token-only UI rule, `Marker`-only pins (MAP-08/D-16 — see scoped exception D-05 above), SwiftData/CloudKit schema rules, accessibility (Dynamic Type, Reduce Motion), TDD expectation.

### Code to reuse / modify (full paths)
- `TripTracker/Models/SchemaV4.swift` — `SavedPlace.stateCode`/`countryCode` (canonical, lines ~57–60) + descriptive `region`; frozen schema, additive optional only.
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — hero map; `regionLabel(for:visibleRegion:)` free function + `RegionHeaderOverlay` (the chips rail extends this); `onMapCameraChange` viewport filter; cluster rendering lands here.
- `TripTracker/Features/Places/PlacesView.swift` — flat filtered list to gain `.searchable` + region sections; `FilteredPlaceListContent` @Query subview pattern.
- `TripTracker/Features/Places/PlaceDetailView.swift` — mark-visited surface (celebration).
- `TripTracker/Features/Tracking/ParkDetailSheet.swift`, `TrailDetailSheet.swift` — mark-visited surfaces (celebration).
- `TripTracker/Features/Tracking/TrackingStats.swift` + `GeoJSONLoader.swift` — canonical-keyed stats/fill (Phase 8); the "first place in a new state" milestone check reads from this pipeline.
- `TripTracker/Theme/` — Theme, ThemeManager, ThemePreset tokens; all new UI + the token cleanup target these.
- Planner Form screens for token cleanup: `TripTracker/Features/Planner/MultiDaySetupView.swift`, `DayTripSetupView.swift`, `PlannerView.swift`, `ItineraryDraftView.swift`, `TripDetailView.swift`, `Components/`.
- `UiInspo/` — AllTrails (chips-over-map), Flighty (celebration drama) reference screenshots.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `regionLabel()` + `RegionHeaderOverlay` (SavedPlacesMapView.swift) — already compute "Southern Utah · 8 here" from the visible region; the chips rail and region derivation build on this.
- `stateCode`/`countryCode` + RegionCatalog display-name mapping (Phase 8) — canonical region identity is already resolved at save time and drives Passport fill; chips reuse it directly.
- `FilterState` (@Observable, injected at app root, session-only) — gains the region filter (D-03) and search text passes alongside it (D-12).
- `@Environment(\.accessibilityReduceMotion)` guard pattern in three views — celebration fallback follows it.

### Established Patterns
- `FilteredPlaceListContent` captures filter values as local constants before `#Predicate` — search predicate extends this same pattern.
- `onMapCameraChange(frequency: .onEnd)` throttling — cluster recompute hooks into this, no new debounce machinery.
- Custom `BottomSheetView` (not `.sheet(presentationDetents:)`) — unchanged this phase; chips rail must not collide with the sheet peek or the quick-action pill at the bottom edge (top-of-map placement avoids this).

### Integration Points
- Chips rail → `FilterState` region filter → both `SavedPlacesMapView` and `PlacesView` read it; dismissible pill rendered on both tabs.
- Celebration milestone check ("first place in new state") → `TrackingStats`/canonical pipeline at mark-visited time.
- No haptics/sensory feedback exist anywhere yet (grep-verified) — celebration introduces the first; keep it centralized (e.g. one celebration component/modifier) so all four surfaces stay consistent.
- No onboarding/first-launch code exists — the import-onboarding flag will be a new `@AppStorage`-style bit.

</code_context>

<specifics>
## Specific Ideas

- Deliberate vocabulary split: **chips = canonical** ("Utah"), **list sections = descriptive** ("Southern Utah") — the chips are navigation, the sections are the user's own trip language.
- Passport-bridge copy direction: "Utah added to your Passport."
- Cluster bubbles should feel AllTrails/Apple-Maps standard, themed with tokens — count in the bubble, tap to zoom.
- Don't regress the dark Dusk Places screen — audit calls it "the best screen in the app"; `.searchable` theming must hold that bar.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 9-region-experience-premium-polish*
*Context gathered: 2026-07-05*
