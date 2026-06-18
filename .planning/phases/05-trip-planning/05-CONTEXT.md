# Phase 5: Trip Planning - Context

**Gathered:** 2026-06-17
**Status:** Ready for planning

<domain>
## Phase Boundary

Turn saved places into trips: generate a same-day itinerary from places near a start point, build multi-day itineraries from a region, give honest feasibility feedback, let the user manually edit stops, export the route to Apple/Google Maps, and mark a trip complete to update visited status. Covers PLAN-01..PLAN-06.

**In scope:** day-trip generation (PLAN-01), multi-day builder (PLAN-02), feasibility warnings (PLAN-03), manual stop editing with recalc (PLAN-04), route export to map apps (PLAN-05), mark-trip-complete → visited status (PLAN-06).

**Out of scope (other phases / deferred):** AI-backed itinerary generation or feasibility, transit/cycling/walking transport modes, opening-hours/time-of-day scheduling, group/collaborative planning, PDF or shareable-link export.

**Mode:** MVP — deterministic, on-device, lean. Lean on warnings over hard constraints.
</domain>

<decisions>
## Implementation Decisions

### Day-Trip Assembly (PLAN-01)
- **D-01:** Auto-fill, then trim. Given a start point + radius, the planner auto-selects the best nearby saved places, builds an ordered route, and the user removes unwanted stops. This is the core "what can I hit today from here?" loop — the user should see a usable itinerary immediately, not assemble it manually.
- **D-02:** Default cap ~4–5 stops per generated day trip. The auto-fill respects this cap; the user can manually add more (which then surfaces feasibility warnings rather than being blocked).

### Feasibility Rules (PLAN-03)
- **D-03:** Default "too much driving" threshold is ~6 hours/day, user-configurable (Settings). Road-trip-tolerant default; flags only genuinely long-haul days.
- **D-04:** Warnings are **warn-only, never blocking.** Inline warnings for excessive driving, overpacked days, and backtracking; the user can always commit ("plan anyway"). Honest, non-paternalistic — fits the product tone.
- **D-05:** Include a **simple backtracking heuristic** this phase (flag a stop that adds a significant detour versus the route's overall direction), alongside the driving-time and overpacked-stops checks.

### Drive-Time Engine (PLAN-01 / PLAN-04)
- **D-06:** **Hybrid** drive times. Instant haversine/avg-speed estimate for generation, ordering, and live manual edits; `MKDirections` refinement when a trip is opened/committed. Keeps the UX fast while final numbers are accurate, and minimizes routing API calls. Routing sits behind a **mockable service wrapper** (no live `MKDirections` calls in unit tests — testing rule).
- **D-07:** When `MKDirections` is unavailable (offline, throttled, or a leg fails), fall back to the haversine estimate displayed with a subtle "~estimated" marker. Drive times never vanish or block planning.

### Map Export (PLAN-05)
- **D-08:** Export to **both Apple Maps and Google Maps** via URL schemes (`maps.apple.com` + `comgooglemaps://`, falling back to the Google Maps web URL when the app isn't installed). No SDKs or API keys.
- **D-09:** **Adaptive format** — emit a single multi-waypoint driving route when the stop count is within the target app's waypoint limit; otherwise fall back to an ordered destinations list. (Apple Maps caps waypoints, so a long route can silently drop stops — the list path guarantees nothing is lost.)

### Multi-Day Grouping (PLAN-02)
- **D-10:** **Geographic clustering → ordered days.** Cluster the region's saved places into N geographic groups (one per day), order the clusters into a sensible day sequence, and order stops within each day to minimize cross-day driving.
- **D-11:** Must-include pins are **anchored to their nearest cluster**, then each day is built around its anchor(s). Keeps days geographically tight.
- **D-12:** Days get **geographic auto-labels** derived from the dominant locality/region (e.g., "Day 2 — Moab area"), editable by the user. Reuses `SavedPlace.locality`/`region`.

### Claude's Discretion (MVP defaults — not discussed, locked sensibly)
- **D-13:** **Trip persistence.** A generated itinerary is a **draft until the user explicitly saves it** (mirrors the Phase 4 no-auto-save pattern). Saved trips persist as new `TripPlan` + `ItineraryItem` models added in an **additive `SchemaV4`** — freeze `SchemaV3`, all new fields optional/with defaults, CloudKit private-DB synced (per the frozen-schema migration playbook). Background generation/persistence via `@ModelActor`.
- **D-14:** **Manual editing (PLAN-04):** drag-reorder stops, add a saved place not in the draft, remove a stop; the itinerary recalculates drive times after each edit (instant hybrid estimate, then `MKDirections` refine).
- **D-15:** **Mark Trip Complete (PLAN-06):** sets each itinerary stop's `SavedPlace` visited status and stamps the trip's end date, reusing the existing visited/tracking flow (and `CompletionRecord` where appropriate).
- **D-16:** **Deterministic, on-device planner — no live AI calls** this phase (CLAUDE.md). Keep the `PlannerEngine` protocol boundary clean so an AI-backed implementation could slot in later as a paid layer.
- **D-17:** Planner UI lives in the **existing Planner tab** (`PlannerView` stub). Trip route shown on a MapKit map via `Marker` + `MapPolyline`; all styling through theme tokens (no hardcoded colors/spacing).

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase scope & requirements
- `.planning/ROADMAP.md` §"Phase 5: Trip Planning" — goal + the 6 numbered success criteria (PLAN-01..06).
- `.planning/REQUIREMENTS.md` — PLAN-01..PLAN-06 requirement text + traceability table.
- `.planning/PROJECT.md` — core value ("instantly see only your saved places in a region"), monetization frame (free to collect / paid to optimize → planning is paid value), constraints.

### Project rules / constraints
- `CLAUDE.md` — Apple-first (MapKit / `MKDirections`); NOT a chat-first AI planner; ask before any live AI calls; SwiftData + CloudKit private DB; `@ModelActor` for background contexts; local theme tokens only; service wrappers must be mockable.
- `AGENTS.md` — mirror of CLAUDE.md rules (keep in sync for any rules change).

### Memory / playbooks (agent context, not repo files)
- Frozen-schema migration playbook: never use `migrationPlan:`; freeze old schema enums; new fields optional/default — applies to adding `TripPlan`/`ItineraryItem` as `SchemaV4`.

No additional external specs/ADRs — requirements are fully captured in ROADMAP/REQUIREMENTS + the decisions above.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `TripTracker/Services/PlannerEngine.swift` — `protocol PlannerEngine: Sendable` with `generateDayTrip(from:startingAt:)`. **Refine/extend** this phase for multi-day generation + feasibility; keep it the swappable boundary (D-16). Note the file's own warning: verify `CLLocationCoordinate2D` Sendable; if rejected, introduce a `Coordinate` Sendable wrapper (lat/lon).
- `TripTrackerTests/Mocks/MockPlannerEngine.swift` — existing mock to extend for planner unit tests.
- `TripTracker/Features/Planner/PlannerView.swift` — empty Planner screen stub; the Planner tab is already wired in `TripTracker/App/RootView.swift:36`.
- `TripTracker/Models/SchemaV3.swift` — `SavedPlace` carries `latitude`/`longitude`, `locality`, `region` (used for clustering D-10 and day labels D-12); `CompletionRecord` exists for completion tracking (PLAN-06). Add `TripPlan`/`ItineraryItem` as `SchemaV4`.
- `TripTracker/Models/PlaceEnums.swift` — `PlaceStatus` enum drives visited status (PLAN-06).
- `@ModelActor` precedent: `TripTracker/Services/NPSDataActor.swift`, `TripTracker/Services/ImportBatchActor.swift` (explicit `modelContext.save()`).
- Region filtering / map display: Phase 2 `FilterState` + `SavedPlacesMapView` (uses `Marker`, not custom `Annotation`, for pin performance).

### Established Patterns
- **No-auto-save** (Phase 4): present a draft; persist only on explicit user action (→ D-13).
- **Service wrappers mockable; no live external APIs in unit tests** → routing/drive-time engine must be injected behind a protocol (D-06).
- **Additive `VersionedSchema`** before any synced model change; `@ModelActor` for background writes; `Marker` for pins; theme tokens for all UI.

### Integration Points
- New routing/drive-time service (`MKDirections` wrapper) — first use of `MKDirections` in the app.
- New `SchemaV4` (TripPlan/ItineraryItem) added to the `ModelContainer` schema in `TripTrackerApp.swift` (and the test containers — see the cross-version schema-cast pitfall: test containers must register the schema version the test body uses).
- `MapPolyline` for rendering the route on the planner map (new).
- PLAN-06 hooks into the existing visited/tracking flow + `CompletionRecord`.

</code_context>

<specifics>
## Specific Ideas

- "What can I hit today from here?" is the framing for the day-trip generator — start point + radius → immediate ranked, ordered itinerary (D-01).
- Feasibility tone: surface honest numbers ("~5.5h driving", "tight day") and let the user decide — never block (D-04).
- Day labels like "Day 2 — Moab area" derived from locality/region (D-12).

</specifics>

<deferred>
## Deferred Ideas

- **AI-backed itinerary generation / feasibility analysis** — the product's paid/AI layer; keep the `PlannerEngine` boundary clean for it but do not build it now (CLAUDE.md: not a chat-first AI planner).
- **Transport modes beyond driving** (transit, cycling, walking) — MVP is driving-only.
- **Opening-hours / time-of-day scheduling** of stops — future refinement.
- **Group / collaborative trip planning** — social-hybrid scope, its own phase.
- **PDF and shareable-link export** — PLAN-05 here is map-app routes only; richer export formats deferred.

None of the above were folded into this phase — discussion stayed within the PLAN-01..06 boundary.

</deferred>

---

*Phase: 5-trip-planning*
*Context gathered: 2026-06-17*
