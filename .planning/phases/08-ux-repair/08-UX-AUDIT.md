# Hands-On UX Audit — TripTracker v1.1 (2026-07-03)

**Method:** Built Debug, installed on iPhone 17 Pro simulator (iOS 26.2), driven as a
first-time user via synthetic input: saved "Zion National Park" through the real search
flow, marked it visited, seeded 500 test places (Settings → Developer), exercised Map,
Places, Passport, Planner, Settings, dark mode + palette switching. SwiftData store
inspected directly (sqlite) to verify what capture actually persisted.

**Reliability note:** early in the session a leftover "Clone 1 of iPhone 17" simulator
window (stale XCTest parallel-run clone) was intercepting synthetic taps. Every failure
below was **retested after killing it** (`xcrun simctl --set testing shutdown all`).
Findings marked *verify by hand* could still be automation artifacts.

**Phase 7 contradiction:** Phase 7 success criteria 2 (quick actions usable from hero)
and 4 (Passport sheet draggable peek→full) **fail in hands-on testing** despite
07-VERIFICATION.md. Both root causes below.

---

## P0 — Core loop breaks

### 1. Quick-action pill renders as a screen-height slab (Map tab, first screen)
- **Symptom:** "Save place / Plan adventure / Import place" pill fills ~70% of screen
  height as a giant vertical capsule from first launch. It hides the map center — after
  saving Zion, the new pin was *behind* the pill — and its filled Capsule background
  consumes taps meant for pins under it. In dark mode it's a huge dark slab.
- **Root cause:** `SavedPlacesMapView.swift` `QuickActionPill` (~line 240-280): the two
  vertical `Divider().frame(width: 1)` inside the HStack accept the full height proposed
  by `.overlay(alignment: .bottom)`, inflating the HStack and its Capsule background.
- **Fix:** `.fixedSize(horizontal: false, vertical: true)` on the pill HStack (or give
  the Dividers an explicit height). Buttons themselves work once layout is fixed.

### 2. Region pipeline never lights the Passport (product-thesis failure)
- **Symptom:** Save Zion via real search → mark visited → Passport shows
  `1 place / 0 states / 0 parks`, no Utah fill. The save→visit→passport payoff never
  happens for a real capture.
- **Evidence:** direct sqlite query of the app-group `default.store`: Zion row has
  `ZREGION = '' (empty)`. Seeded test places have `"Southern Utah"`, `"Pacific
  Northwest"`, etc.
- **Root causes (three misaligned vocabularies + no fallback):**
  1. Capture sets `region: item.placemark.administrativeArea`
     (`AddPlaceViewModel.swift:135`) — returned nil for this MKLocalSearch result; there
     is **no fallback** (no reverse geocode of the coordinate, no parse of the address
     string "Springdale, UT").
  2. When administrativeArea *does* resolve it's typically `"UT"`, but
     `GeoJSONLoader.loadVisitedOverlays(matching:)` matches **exact GeoJSON state names**
     (`"Utah"` in `us-states-20m.geojson`). Codes never match.
  3. `TrackingStats.statesVisited` counts *distinct non-empty region strings*
     (`TrackingStats.swift:59-60`) — `"Pacific Northwest"` counts as a "state".
- **Fix direction:** canonical region model resolved at save time — store state/country
  identity (e.g. ISO/ANSI code + display name) separately from the user-facing
  descriptive region. Backfill via reverse geocoding (`MKReverseGeocodingRequest`, iOS
  26) when placemark fields are nil. Passport fill + stats key off the canonical field;
  the map region header can keep the descriptive one. Schema note: SchemaV4 is frozen —
  additive optional field per the schema playbook (plan-less container, no
  `migrationPlan:`).

### 3. Passport bottom sheet cannot be expanded (Parks/Trails/stats unreachable)
- **Symptom:** No amount of dragging or flicking opened the sheet from peek. This blocks
  the entire Parks/Trails UI. (Phase 7 criterion 4 claimed fixed.)
- **Root causes:** `BottomSheetView.swift:66-97`:
  1. DragGesture attached **only** to the 36×4pt handle Capsule (+8pt padding ≈ 36×20pt
     hit area) — far below 44pt minimum, nearly impossible to grab.
  2. Snap logic bug in `onEnded`: position-based branch compares `currentHeight <
     midpoint`, but `currentHeight` derives only from `state` — it never incorporates
     `dragOffset` — so **any slow drag always snaps back to peek**. Only a flick with
     `predictedEndTranslation > 300` can expand it.
- **Fix:** attach the gesture to the full header region (handle + stats row) with a
  `.contentShape`, and compute the snap from `currentHeight - dragOffset` (or track
  effective height). Consider also tap-on-handle toggles peek/full.
- **Related polish in same area:** stats chips in peek are clipped behind the tab bar
  (labels under "1 0 0" unreadable — bottomInset arithmetic in `TrackingView.swift:91`
  isn't clearing the iOS 26 floating tab bar); globe camera persists any accidental pan
  (mine ended on Antarctica) across tab switches — should re-frame visited content on
  appear.

### 4. Place detail unreachable from the Map tab
- **Symptom A:** tapping a pin shows the peek card; tapping the peek card **clears the
  selection without navigating** — `navigationTarget` push never presents
  (`SavedPlacesMapView.swift:146-149` sets it; `.navigationDestination(item:)` at ~:214
  doesn't fire). Repro'd repeatedly.
- **Symptom B:** rows in the map sheet's place list are plain `PlaceCardView`s with no
  tap action at all (`MapPlaceListContent`, ~:397) — dead ends. Users will tap them.
- **Fix:** wrap list rows in the same navigation as PlacesView; debug why
  `navigationDestination(item:)` doesn't present (suspect: setting `selectedPlace = nil`
  in the same transaction / Map selection binding interplay).

## P1 — Broken or badly misplaced

### 5. Sync banner overlays all screens
- `RootView.swift:56` `.overlay(alignment: .top) { SyncStatusBanner() }` floats over
  every tab: covers the "Places"/"Planner" large titles, covers the **back button** on
  PlaceDetailView, stays glaring **white in dark mode** (unthemed), has no dismiss, and
  duplicates the SIWA button already in Settings.
- **Fix:** move to `safeAreaInset(edge: .top)` or in-flow per-tab placement, theme it
  with tokens, add dismiss/cooldown.

### 6. Trip-type chooser renders as a top-anchored popover
- `PlannerView` "Plan a Trip" → confirmationDialog appears as a bubble pinned to the top
  of the screen with an arrow pointing at nothing. Should present as the standard bottom
  action sheet on iPhone (check the dialog's attachment/source view).

### 7. Multi-Day region suggestion selection (*verify by hand*)
- Suggestion rows ("Utah — Utah, United States") did not respond to repeated synthetic
  taps while sibling Form buttons (must-include rows) worked. May be automation artifact.
- **Definite latent bug regardless:** `selectLocation()`
  (`MultiDaySetupView.swift:~270`) writes `viewModel.locationQuery =
  resolvedLocationName`, which re-fires `.onChange(of: locationQuery)` →
  `searchLocation()` → **suggestions reappear after selection** whenever the resolved
  name differs from the typed query. Guard the onChange (skip when text equals resolved
  name) or use a submitted-vs-editing state.
- Also: must-include list renders all 501 places unsearchable, sorted "1, 10, 100…".

### 8. Small functional gaps
- "Seed 500 Test Places" gives zero feedback on tap (add a toast/count confirmation).
- Saving without choosing a type stores `other` silently — should suggest a type from
  MKMapItem point-of-interest category (Zion → Park; note: no "Park" chip exists in the
  type set at all).
- Map in **manual Dark mode keeps light-style tiles** under dark chrome
  (`preferredColorScheme` is set at app root — TripTrackerApp.swift:59 — but the
  standard-style Map rendered light in Dark/Dusk; investigate).

## P2 — Product gaps vs. the core promise (candidate Phase 9 scope)

The pitch is *"planning a trip to Southern Utah → instantly see only your Southern Utah
pins."* Today region filtering exists only implicitly by panning the map:

1. **No region browser / jump-to-region** — no saved-regions rail or chips that move the
   camera. This is the shortest path to making the core promise tangible.
2. **No clustering / density signal** — with 501 places, MapKit declutter hides most
   markers silently; users can't see where their saves concentrate.
3. **Places list won't scale** — no search field, no region grouping, no sort control;
   one flat alphanumeric list of 500.
4. **No payoff moment** — marking a National Park visited produces zero celebration (no
   stamp animation / haptic), and doesn't connect to the NPS parks checklist or state
   fill (separate systems).
5. **No onboarding** — nothing anywhere surfaces the TikTok/share-sheet import path (the
   flagship capture story) to a new user.
6. **Premium seams:** Form-based screens (Multi-Day setup) drop to stock iOS chrome;
   ~11 hard-coded color usages (`.white` tints/foregrounds in Planner CTAs,
   `Color.black.opacity` overlays, `.red` in Settings) and ~12 hard-coded
   `.font(.system(size:))` bypass the token system; empty states are plain SF symbols;
   no motion or haptics anywhere.

## What's genuinely good (don't regress)
- Capture speed: search → save in 3 taps, fast and smooth.
- Theme system: 6 palettes × light/dark, live switching; dark Dusk Places is the best
  screen in the app.
- Viewport-filtered place list updates correctly on pan; visited/want-to-go tint split.
- Accessibility hygiene: Reduce Motion checks, a11y labels throughout.
- Planner architecture (day/multi-day, must-include, feasibility, export) is all real.

## Not tested this session
Share-extension import (TikTok path), KMZ/KML import, end-to-end trip generation
(blocked by #7), NPS parks list UI (blocked by #3), CloudKit 2-device sync.

## Simulator state left behind
iPhone 17 Pro (C4F04A59): 500 seeded test places + Zion (visited), theme set to
Dark/Dusk. Erase with `xcrun simctl erase` or delete the app if a clean slate is needed.

Screenshots from the walkthrough: `/tmp/tt-*.png` (volatile — will not survive reboot).
