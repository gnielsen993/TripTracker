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
- ✓ PLACE-01: Manual place save with name, coordinates, type, notes, priority — Phase 2
- ✓ PLACE-02: Save a place by sharing a TikTok/Instagram/Maps URL (share sheet) — Phase 4
- ✓ PLACE-03: Duplicate-proximity signal when saving near an existing pin — Phase 2
- ✓ PLACE-04: Place types (hike, food, viewpoint, pull-off, activity, lodging, city/region) — Phase 2
- ✓ PLACE-05: Edit any field of a saved place after capture — Phase 2
- ✓ MAP-01: All saved places as pins on a full-bleed map — Phase 2
- ✓ MAP-02: Region browsing — chips rail + camera jump + persistent region filter scopes pins — Phases 2, 9
- ✓ MAP-03: Filter by place type, priority, and visited/unvisited status — Phase 2
- ✓ MAP-04: Visited vs. want-to-go pins visually distinct — Phases 2, 3
- ✓ MAP-05: List view with the same filters, plus search + region-grouped sections — Phases 2, 9
- ✓ MAP-08: Marker-only pins for 500+ pin performance (cluster bubbles the sole scoped exception) — Phases 2, 9
- ✓ IMPORT-01: Extract likely place name and location from a shared URL — Phase 4
- ✓ IMPORT-02: Confidence level (high/medium/low) per extracted location — Phase 4
- ✓ IMPORT-03: User confirms or corrects the extracted place before saving — Phase 4
- ✓ PLAN-01: Generate a day trip from saved places near a starting point — Phase 5
- ✓ PLAN-02: Build a multi-day trip from saved places in a chosen region — Phase 5
- ✓ PLAN-03: Flag feasibility issues (too much driving, overpacked days) — Phase 5
- ✓ PLAN-04: Export a trip itinerary (Apple/Google Maps) + manual stop edit + mark-complete — Phase 5

### Active

*(None — v1.0 MVP shipped. Next milestone requirements defined via `/gsd:new-milestone`.)*

### Out of Scope

- Generic "top 10 in Paris" recommendations — value must come from the user's own saved places
- Open-ended AI chatbot interface — structured inputs and refinements only
- Public social feed or follower system — social sharing is a later consideration, not v1
- Booking or affiliate integrations — earn trust as a planning tool first
- Always-on background location tracking — location only when user explicitly needs it
- Google Maps automatic star import — complex OAuth/scraping, consider manual KMZ import later

## Context

- **v1.0 MVP shipped 2026-07-07**: 9 phases, 44 plans, ~18,600 LOC Swift across 83 files. Full save→organize→plan→track loop is live. Full unit suite green; 11 on-device human-verification items deferred (see STATE.md Deferred Items) — no functional gaps. Not yet submitted to the App Store; CloudKit Dev→Prod promotion gate (Phase 6) is the remaining hard gate before submission.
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
| Local theme system, not shared DesignKit | TripTracker is a social hybrid needing a distinct branded look; DesignKit is ecosystem shell chrome | ✓ Good — 6-palette theme shipped; Phase 9 token sweep confirmed zero hard-coded styling in Features/ |
| CloudKit + SIWA as foundation, not bolt-on | Apple ecosystem first for cost, speed, privacy posture, and maintenance simplicity | ✓ Good — two-device sync verified in Phase 1; no backend needed through v1.0 |
| SwiftData for user-owned local data | Standard persistence for Apple ecosystem; keeps data local and user-owned | ✓ Good — VersionedSchema through SchemaV4; migration playbook established (avoid migrationPlan:) |
| Adventure tracking in early phases | User wants visual "where I've been" record from day one — it's a core retention loop, not a feature add | ✓ Good — fill map + parks/trails + Phase 9 celebration moment landed the retention loop |
| TikTok share-sheet capture (not automation) | Share sheet is the correct iOS-native capture path; full automation requires backend and app review risk | ✓ Good — thin App Group trigger + on-device extraction; no place data leaves the device |
| Free collection, paid planning intelligence | Saved-place database is the user's asset; paywall should be on optimization, not ownership | — Pending — monetization not yet implemented; deferred past v1.0 |
| Map-first, not list-first | The geographic filter ("show me Southern Utah") is the core interaction — map is the product, list is secondary | ✓ Good — Phase 7 made the app map-first; Phase 9 region chips rail made the core promise explicit |
| Marker-only map pins (MAP-08) | System-drawn Markers required for 60fps at 500+ pins; custom Annotation kills performance | ✓ Good — held across the app; Phase 9 cluster bubbles are the single scoped Annotation exception at low zoom |
| TDD RED→GREEN per phase | Write failing tests as features are built; pure logic + persistence + import + feasibility | ✓ Good — Phase 9 anchored 4 RED suites in wave 1, each going GREEN in the owning wave |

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
*Last updated: 2026-07-07 after v1.0 MVP milestone — 9 phases / 44 plans shipped (foundation → save loop → adventure tracking → import → trip planning → pre-launch hardening → navigation overhaul → UX repair → region experience & premium polish). All v1 place/map/import/plan/track requirements validated. Remaining before App Store: CloudKit Dev→Prod promotion + on-device human verification (11 deferred items). Next: `/gsd:new-milestone`.*
