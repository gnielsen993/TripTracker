# Phase 08 — UX Repair: Proposed Plan Breakdown

Pre-planning sketch consumed by `/gsd-plan-phase 08`. Findings, root causes, and
file:line citations live in `08-UX-AUDIT.md`; this file maps them to executable plans
with waves, dependencies, and test expectations (TDD per CLAUDE.md).

## Proposed plans

### Wave 1 — independent, parallelizable

**08-01: Quick-action pill layout + map→detail navigation** *(audit #1, #4)*
- Fix `QuickActionPill` giant-capsule blowup: constrain the two vertical `Divider`s /
  `.fixedSize(horizontal: false, vertical: true)` on the HStack
  (`SavedPlacesMapView.swift` ~240-280).
- Make peek-card tap actually push `PlaceDetailView` — debug why
  `.navigationDestination(item: $navigationTarget)` never presents (suspect interplay
  with clearing `selectedPlace` in the same transaction).
- Make `MapPlaceListContent` rows navigate to detail (currently inert `PlaceCardView`s).
- Tests: snapshot/layout guard that pill height ≤ ~80pt under a proposed full-screen
  overlay; navigation unit test if feasible, else UAT checklist item.
- Files: `Features/Map/SavedPlacesMapView.swift` only → no overlap with 08-02/08-03.

**08-02: Region pipeline — canonical state/country identity** *(audit #2 — the big one)*
- Additive optional fields on SavedPlace (SchemaV4 frozen → follow the schema playbook:
  plan-less ModelContainer, never `migrationPlan:`, all new fields optional/default):
  e.g. `stateCode: String?`, `countryCode: String?` alongside the existing free-text
  `region`.
- Resolve at save time in capture paths (manual search, share-extension import, KMZ):
  from placemark when present; fallback `MKReverseGeocodingRequest` (iOS 26) on the
  coordinate when nil. Never leave both empty for a geocoded place.
- Passport: `TrackingStats.statesVisited` + `GeoJSONLoader.loadVisitedOverlays(matching:)`
  key off canonical codes mapped to GeoJSON feature names (single lookup table
  code→"Utah"); stop counting free-text regions as states.
- Backfill: lightweight migration pass for existing places with coordinates but no code
  (reverse geocode lazily or on Passport load).
- Tests: unit tests for code→GeoJSON-name mapping, stats dedup, nil-placemark fallback
  (mock the geocoding service — no live API in tests).
- Files: Models (additive), `AddPlaceViewModel`, import services, `TrackingStats`,
  `TrackingViewModel`, `GeoJSONLoader`.

**08-03: Bottom sheet usability** *(audit #3; supersedes Phase 7 D-08 claim)*
- Enlarge drag surface: gesture on full header region (handle + stats row) via
  `.contentShape`, keep ScrollView conflict avoidance in Full state (the original
  Pitfall 4 only requires the gesture not be on the outer VStack *content*).
- Fix snap logic: `onEnded` must evaluate `currentHeight - dragOffset` (effective
  height), not the state-derived `currentHeight` that never changes mid-drag.
- Optional: tap on handle toggles peek/full.
- Fix Passport peek stats clipping behind the iOS 26 floating tab bar (bottomInset
  arithmetic, `TrackingView.swift:91`); re-frame globe camera to visited content on tab
  entry instead of persisting accidental pans.
- Tests: extend `bottomSheetTargetOffset` unit tests with drag-offset snap cases.
- Files: `Features/Map/BottomSheetView.swift`, `Features/Tracking/TrackingView.swift`.

### Wave 2 — after Wave 1 (shared chrome / smaller surfaces)

**08-04: Chrome + dialog fixes** *(audit #5, #6, #7, #8)*
- Sync banner: `safeAreaInset(edge: .top)` (or per-tab in-flow), theme tokens (dark mode
  variant), dismiss with cooldown; remove duplicate SIWA emphasis (Settings row stays).
  `App/RootView.swift:56`.
- Trip-type chooser presents as bottom action sheet on iPhone (fix
  confirmationDialog anchoring in `PlannerView`).
- Multi-Day region selection: guard `selectLocation()`'s write-back to `locationQuery`
  re-firing the `.onChange` search (suggestions reappear after selection);
  hand-verify the unresponsive-suggestion-row report while in there. Add search/filter
  to the 500-row must-include list.
- Type inference on save: suggest PlaceType from MKMapItem POI category (and decide
  whether a `park` type is added — enum change, check CloudKit/schema impact).
- Manual Dark mode should render dark map tiles (preferredColorScheme is set at app
  root — TripTrackerApp.swift:59 — but standard-style Map rendered light; investigate).
- Seed button feedback (DEBUG-only toast/count).

## Verification gate for the phase

Re-run the hands-on loop on simulator: fresh install → save a real place via search →
it's visible and tappable on the map (no slab) → detail reachable from pin AND list row
→ mark visited → Passport stats count the state and the polygon fills → sheet opens
with a slow drag → no banner over any nav bar → dark mode coherent (tiles + banner).
That exact walkthrough failing is what invalidated Phase 7's verification — the gate
must be experiential, not test-suite-only.

## Explicitly out of scope (Phase 9)

Region browser/jump, clustering/density, Places search + region grouping, visited
celebration moment, theme-token sweep of hard-coded fonts/colors, import onboarding.
