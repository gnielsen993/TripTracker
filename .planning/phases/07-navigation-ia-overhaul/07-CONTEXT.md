# Phase 7: Navigation & IA Overhaul - Context

**Gathered:** 2026-06-28
**Status:** Ready for planning

<domain>
## Phase Boundary

Re-wire the app's tab structure and entry point so it is **map-first**, remove the dead placeholder Home tab, surface quick actions on the hero, and make the visited-tracking tab (renamed **Passport**) both reachable and legible. This is **presentation / navigation only** — no SwiftData schema change, no new product capabilities. Existing screens (`SavedPlacesMapView`, `TrackingView`, `BottomSheetView`) are re-wired and lightly enhanced, not rebuilt.

In scope: tab set/order change, Home removal, hero quick-actions pill, region-aware hero header, Passport rename, Passport bottom-sheet reachability bug fix, Passport empty state.
Out of scope: new features (search, social/sharing, AI import, monetization), schema changes, the broader v1.1 backlog.

</domain>

<decisions>
## Implementation Decisions

### Tab structure
- **D-01:** Final tab lineup is **5 tabs, Map first**: `Map · Places · Passport · Planner · Settings`. (Was: Home · Places · Map · Tracking · Planner · Settings.)
- **D-02:** **Delete the Home tab entirely** — `HomeView` is a dead `ContentUnavailableView` placeholder ("Quick actions will live here") and is removed, not repurposed. No empty/dead tab may remain.
- **D-03:** The **saved-places Map (`SavedPlacesMapView`) becomes the hero / first tab.** The "special" feel comes from the immersive full-bleed map landing itself — NOT from a composed/sectioned home screen (composed-home was explicitly rejected; see Deferred).
- **D-04:** Keep the **Places list as its own tab** (not folded into the Map). 5 tabs, not 4.

### Hero screen
- **D-05:** Add a **region-aware header overlay** on the hero map that updates as the user pans — e.g. "Southern Utah · 8 saved here". It dramatizes the app's core promise ("instantly see only your saved places in a region") on the landing screen. Theme-tokened, subtle, non-blocking. Source the region/count from the visible map region + saved pins within it.
- **D-06:** **Quick actions live in a floating pill bar** near the bottom of the hero (above the tab bar): at minimum **Save place** and **Plan adventure**, plus **Import** if it fits. This replaces the single Add-Place FAB currently on `SavedPlacesMapView` (consolidate — do not ship both a lone FAB and a pill). Planner must reconcile the pill with the Map's existing bottom sheet (places peek) so they don't collide at the bottom edge.

### Passport tab (formerly "Tracking")
- **D-07:** Rename **"Tracking" → "Passport"** consistently: tab label, navigation titles, code/comments where user-facing, and any references. (Name is LOCKED — user chose Passport over Atlas/Visited/Been.) Icon: revisit during planning (currently `globe.americas.fill`) — keep globe unless a clearer Passport metaphor emerges; this is Claude's discretion.
- **D-08:** **Fix the stuck/off-screen bottom sheet (BUG).** On the Passport tab the shared `BottomSheetView` rests off-screen — only the top edge shows and it cannot be grabbed/dragged, making stats/parks/trails unreachable. Target behavior: the sheet **rests at a clearly-visible "tall peek" above the tab bar**, showing the stat chips plus a **"drag up for parks & trails" hint**, and is grabbable into the full state. The same component works on the Map tab, so the defect is in how `TrackingView` hosts it (ignores safe area + hides nav bar + sits over the tab bar) — diagnose the GeometryReader height / safe-area / tab-bar interaction rather than rewriting the sheet.
- **D-09:** **Guided empty state** when the user has no visited places/parks/trails: the globe plus a clear card — "Mark places, parks, and trails visited to fill your Passport" — with a shortcut to do so. Teaches the visited loop instead of showing a blank globe.

### Claude's Discretion
- Exact pill styling, icon set, and animation (within theme tokens + Reduce Motion).
- Passport tab SF Symbol choice.
- Precise "tall peek" height fraction and the exact safe-area/tab-bar fix for D-08.
- Region-name resolution approach for D-05 (e.g. reverse-geocode the visible center vs. derive from pins' stored `region`/`country`) — researcher to recommend; prefer reusing pins' stored region data over new geocoding calls if accurate enough.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project constraints
- `CLAUDE.md` — theme-token-only UI rule, `Marker`-only map pins (MAP-08/D-16), SwiftData/CloudKit constraints, accessibility (Dynamic Type, Reduce Motion).
- `.planning/ROADMAP.md` §"Phase 7: Navigation & IA Overhaul" — goal, NAV-01..NAV-05, success criteria, cross-cutting constraints.

### Code to reuse / modify (full paths)
- `TripTracker/App/RootView.swift` — the `TabView` that defines all 6 tabs (tab removal/reorder happens here).
- `TripTracker/Features/Home/HomeView.swift` — dead placeholder to DELETE.
- `TripTracker/Features/Map/SavedPlacesMapView.swift` — becomes the hero; currently hosts the Add-Place FAB + a `BottomSheetView` places peek.
- `TripTracker/Features/Map/BottomSheetView.swift` — shared two-state sheet (`peekFraction 0.25` / `fullFraction 0.80`, GeometryReader-based `targetOffset`); central to the D-08 bug.
- `TripTracker/Features/Tracking/TrackingView.swift` — the Passport screen; hosts the globe (`TrackingMapView`) + `BottomSheetView`; `.ignoresSafeArea(.all)` + `.toolbarVisibility(.hidden)` are suspects for the sheet bug.
- `TripTracker/Features/Tracking/TrackingMapView.swift`, `TrackingViewModel.swift` — globe + stats/annotations (referenced for empty-state wiring).

[No external ADRs/specs — requirements captured in ROADMAP.md Phase 7 + decisions above.]

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `BottomSheetView` (peek/full draggable sheet) — reused by both Map and Tracking; the Passport "tall peek + hint" (D-08) extends this rather than replacing it.
- `SavedPlacesMapView` — already `Marker`-only with a FAB and an `onMapCameraChange`-style region awareness available for the D-05 region header.
- `StatChipView` / `StatsView` — already render the Passport stat chips; reused in the tall-peek header.
- Theme tokens (`theme.colors/spacing/radii/typography`) — all new UI must use these (no hard-coded values).

### Established Patterns
- Custom `BottomSheetView` is used instead of `.sheet(presentationDetents:)` (D-14) — keep this pattern; the DragGesture is intentionally attached to the handle only (Pitfall 4).
- Tabs are a flat `TabView` in `RootView.swift` — reorder/remove by editing this single view.
- Region filtering is camera-driven on the Map (the app's core "see only this region" interaction) — the D-05 header taps the same signal.

### Integration Points
- `RootView.swift` `TabView` — the single edit point for tab set/order/removal.
- Hero pill quick-actions wire to existing flows: Add-Place (already on the map) and the Planner entry (`PlannerView`); Import wires to the existing import path.
- Passport empty state reads the same `@Query`-backed visited counts already in `TrackingView`.

</code_context>

<specifics>
## Specific Ideas

- Hero header copy style: "Region · N saved here" (e.g., "Southern Utah · 8 here"), updating live on pan.
- Quick-actions pill contents: Save place, Plan adventure (+ Import if it fits).
- Passport empty-state copy direction: "Mark places, parks, and trails visited to fill your Passport."
- Sheet hint copy direction: "drag up for parks & trails".
- Name "Passport" is locked.

</specifics>

<deferred>
## Deferred Ideas

- **Composed home screen** (map hero + scrollable sections: recent saves, active trip) — rejected for this phase; the immersive map is the hero. Revisit if the home needs more later.
- **Demo/sample fill preview** on an empty Passport (faint teaser fill) — deferred in favor of the simpler guided empty state.
- **Floating-pill vs FAB elsewhere** — only the hero gets the pill this phase; other screens keep their current affordances.

</deferred>

---

*Phase: 7-navigation-ia-overhaul*
*Context gathered: 2026-06-28*
