# TripTracker

## What This Is

TripTracker is a personal adventure database and trip planner for iOS. Users save places they discover — primarily from TikTok, but also Instagram, Google Maps, and anywhere else — to a geographic map organized by region. When planning a trip to Southern Utah, they instantly see only their Southern Utah pins instead of scrolling past Iceland and PNW saves. As they visit places, they build a visual record of where they've been: a visited map, state/country fill, national parks and trails completed, and personal adventure stats.

## Core Value

When you're planning a trip to a specific region, instantly see only your saved places there — not your entire bucket list mixed together.

## Requirements

### Validated

- ✓ Local theme system (ThemePreset, ThemeManager, 6 adventure palettes: Forest/Navy/Sand/Sage/Stone/Dusk) — Phase 0
- ✓ SavedPlace SwiftData model with place type, priority, status, source enums — Phase 0
- ✓ App structure (App/ Features/ Models/ Theme/) — Phase 0
- ✓ SIWA + CloudKit entitlements wired — Phase 0
- ✓ Swift 6, iOS 26.x target, 5-tab shell (Home/Places/Map/Planner/Settings) — Phase 0
- ✓ TRACK-01: Mark place visited with date (PlaceDetailView + markVisited/unmarkVisited) — Phase 3
- ✓ TRACK-02: Visited places get teal polygon fill on globe — Phase 3
- ✓ TRACK-03: Globe fill map of visited states/countries (GeoJSONLoader + MapPolygon overlays) — Phase 3
- ✓ TRACK-04: National Parks checklist (NPS API + ParkDetailSheet mark-visited) — Phase 3
- ✓ TRACK-05: Trails checklist (bundled trails.json + TrailDetailSheet mark-completed) — Phase 3
- ✓ TRACK-06: Personal stats (places/states/countries/parks/trails) updating live — Phase 3
- ✓ TRACK-07: Tracking tab fully separate from places pin map (TRACK-08 separation) — Phase 3

### Active

**Place collection**
- [ ] PLACE-01: User can manually save a place with name, coordinates, type, notes, and priority
- [ ] PLACE-02: User can save a place by sharing a TikTok URL to the app (share sheet)
- [ ] PLACE-03: App signals a potential duplicate when saving a place near an existing pin
- [ ] PLACE-04: Place types cover: hike, food/restaurant, viewpoint, pull-off, activity, lodging, city/region
- [ ] PLACE-05: User can edit any field of a saved place after capture

**Map & browsing**
- [ ] MAP-01: User sees all saved places as pins on a map
- [ ] MAP-02: User can browse by region — zooming or selecting an area shows only those pins
- [ ] MAP-03: User can filter by place type, priority, and visited/unvisited status
- [ ] MAP-04: Visited and want-to-go pins are visually distinct on the map
- [ ] MAP-05: User can view saved places as a list with the same filters as the map

**TikTok import**
- [x] IMPORT-01: App extracts a likely place name and location from a shared TikTok URL — *Validated in Phase 4: import-capture*
- [x] IMPORT-02: App shows confidence level for each extracted location (high/medium/low) — *Validated in Phase 4: import-capture*
- [x] IMPORT-03: User confirms or corrects the extracted place before saving — *Validated in Phase 4: import-capture*

**Trip planning**
- [x] PLAN-01: User can generate a day trip from saved places near a starting point — *Validated in Phase 5: trip-planning*
- [x] PLAN-02: User can build a multi-day trip from saved places in a chosen region — *Validated in Phase 5: trip-planning*
- [x] PLAN-03: App flags feasibility issues (too much driving, overpacked days) — *Validated in Phase 5: trip-planning (per-day feasibility)*
- [x] PLAN-04: User can export a trip itinerary (Apple Maps / Google Maps); also manual stop editing + mark-complete — *Validated in Phase 5: trip-planning*

### Out of Scope

- Generic "top 10 in Paris" recommendations — value must come from the user's own saved places
- Open-ended AI chatbot interface — structured inputs and refinements only
- Public social feed or follower system — social sharing is a later consideration, not v1
- Booking or affiliate integrations — earn trust as a planning tool first
- Always-on background location tracking — location only when user explicitly needs it
- Google Maps automatic star import — complex OAuth/scraping, consider manual KMZ import later

## Context

- **Phase 0 is shipped**: Swift 6, SwiftData model, local theme, CloudKit/SIWA entitlements, tab shell — all placeholder stubs beyond that
- **Primary user**: People who save TikTok travel content and lose it in favorites; road-trippers who collect regional pins across PNW, Utah, Europe, etc.
- **The real pain**: Not lack of inspiration — it's that inspiration is scattered across TikTok favorites, Google Maps pins, screenshots, and memory, making it impossible to plan a specific regional trip without sifting through everything
- **Adventure tracking is a first-class feature**: User wants to see where they've been visually (visited map, state fills, park stamps, stats) from the start — not a late bolt-on
- **Duplicate pain**: Saving the same waterfall 10 times from different TikToks without realizing it — deduplication by proximity is a real product need
- **Google Maps migration**: User has existing Google Maps pins they'd want to bring over

## Design Direction

UI inspiration: `UiInspo/` (AllTrails iOS 26, Flighty iOS 12, Tesla iOS 9)

- **Full-bleed hero + bottom sheet**: Map or globe fills the screen; a sheet slides up over it with content. Never navigate away from the map unless necessary. This is the primary UI pattern across all three reference apps.
- **Map as primary surface** (AllTrails): Pins fill the screen; horizontal scrollable filter chips float on top; results appear in a bottom sheet peek. No separate "list view" navigation — the sheet IS the list.
- **Globe/map as emotional hero** (Flighty): The adventure tracking screen should be a full-screen visited-countries fill map (globe or flat), not a small dashboard widget. The "wow" moment is seeing where you've been rendered dramatically — sheet slides up for stats and checklists.
- **Dark, premium, confident** (Tesla + Flighty): The dark adventure palettes (Stone, Dusk, Navy) are the right direction. UI doesn't over-explain. Status and data are presented cleanly.
- **Minimal floating controls**: A few purposeful floating buttons (layers, filter, location) — not a cluttered toolbar.

## Constraints

- **Tech / Stack**: SwiftUI, Swift 6, iOS 26.x floor — no exceptions without explicit decision
- **Tech / Persistence**: SwiftData for local user-owned data; CloudKit for sync — no first-party backend unless a feature clearly requires it
- **Tech / Auth**: Sign in with Apple only — no email/password unless a specific backend need emerges
- **Tech / Design**: Local `Theme/` module only — no dependency on shared `../DesignKit`
- **Tech / Maps**: MapKit for all map UI — external map APIs behind service wrappers only
- **Product / Capture**: Capturing a place must be fast — if saving feels slow, the core loop fails
- **Product / Monetization**: Free to collect, paid to optimize — capture and basic map/list are always free; AI import, route optimization, export, group planning are paid value
- **Privacy**: Ask for location only when the user clearly benefits (nearby mode, local planning); never upload personal place data to AI without explicit disclosure
- **Privacy**: No API keys or secrets committed to the repo
- **Testing**: TDD — write tests as features are built, not after; unit tests for pure logic, persistence round-trips, import parsing, and feasibility; service wrappers must be mockable

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Local theme system, not shared DesignKit | TripTracker is a social hybrid needing a distinct branded look; DesignKit is ecosystem shell chrome | — Pending |
| CloudKit + SIWA as foundation, not bolt-on | Apple ecosystem first for cost, speed, privacy posture, and maintenance simplicity | — Pending |
| SwiftData for user-owned local data | Standard persistence for Apple ecosystem; keeps data local and user-owned | — Pending |
| Adventure tracking in early phases | User wants visual "where I've been" record from day one — it's a core retention loop, not a feature add | — Pending |
| TikTok share-sheet capture (not automation) | Share sheet is the correct iOS-native capture path; full automation requires backend and app review risk | — Pending |
| Free collection, paid planning intelligence | Saved-place database is the user's asset; paywall should be on optimization, not ownership | — Pending |
| Map-first, not list-first | The geographic filter ("show me Southern Utah") is the core interaction — map is the product, list is secondary | — Pending |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd-transition`):
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone** (via `/gsd:complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-07-07 — Phase 9 complete (region-experience-premium-polish: all 6 P2 audit items shipped — region chips rail with camera jump + persistent FilterState region filter, grid-cluster count bubbles with zoom threshold (Marker-only invariant preserved), Places search + region-grouped sections, tiered celebration moment (app's first haptic + milestone passport-stamp overlay across all four mark-visited surfaces, Reduce Motion-aware), and a theme-token cleanup that zeroed hard-coded colors/fonts in Features/. TDD RED→GREEN across 4 test suites, full unit suite green; 12/14 code-review findings fixed (2 deferred — 1 explicit no-ship-blocker, 1 product decision). 8 on-device perceptual items persisted in 09-HUMAN-UAT.md for device testing.*
